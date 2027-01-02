#!/usr/bin/env bash
# test-template.sh — render the Copier template into a temp dir and validate it.
#
# Usage: ./scripts/test-template.sh <profile> [full|renovate-config|ruleset-matrix|test-workers]
#        ./scripts/test-template.sh <profile> render-only <destination> <source>
# Profiles: minimal | web | webapp | iac | full | meta
#
# IMPORTANT: files with CONDITIONAL NAMES are never even compiled by jinja
# unless some profile makes the condition true (copier skips files whose
# rendered name is empty). Every [% if ... %]-named file must be covered by
# at least one profile below, or syntax errors in it ship silently.
#
# Copier facts this script depends on (verified against copier 9.x):
#   - Without --vcs-ref, copier renders the LATEST TAG, not your working tree.
#   - With --vcs-ref=HEAD on a local path, copier auto-includes dirty AND
#     untracked changes via a throwaway wip commit in a temp clone
#     (DirtyLocalWarning). The real working tree is never touched.
set -euo pipefail

# Git hooks export GIT_DIR/GIT_WORK_TREE (in a linked worktree GIT_DIR points at
# .git/worktrees/<name>). Left set, the rendered project's `git init` re-targets
# the CALLING repo instead of the temp dir and the render never becomes a repo
# (actionlint then fails with "no project was found"). Sanitize unconditionally.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

# git's auto-gc detaches and prunes loose objects. When it fires inside one of
# the throwaway repos this script (and copier) creates, it can delete objects
# out from under a concurrent reader — a local `git clone` hardlinking
# objects/, or Python's rmtree of a temp clone. Disable it for every git this
# script spawns; GIT_CONFIG_* env is inherited by copier's git subprocesses.
# scripts/test-template-update.sh carries the same guard.
export GIT_CONFIG_COUNT=2
export GIT_CONFIG_KEY_0=gc.auto GIT_CONFIG_VALUE_0=0
export GIT_CONFIG_KEY_1=gc.autoDetach GIT_CONFIG_VALUE_1=false

profile="${1:-minimal}"
validation_scope="${2:-full}"
case "$validation_scope" in
full | renovate-config | ruleset-matrix | test-workers) ;;
render-only)
    if [ "$#" -ne 4 ]; then
        echo "render-only needs a destination and a Copier source" >&2
        exit 2
    fi
    ;;
*)
    echo "Unknown validation scope: ${validation_scope}" >&2
    exit 2
    ;;
esac
repo_root="$(cd "$(dirname "$0")/.." && pwd)"

# Per-job temp root. `task test:template:all` runs six of these renders and the
# update test concurrently, and every job's subprocesses — copier's own
# `copier._vcs.clone.*` dirs above all — drop scratch directories straight into
# the shared $TMPDIR. Owning a private root and pointing TMPDIR at it means no
# sibling job can create, write, or remove a path this job holds: isolation by
# construction rather than by unique naming, and one `rm -rf` reclaims all of
# it. See issue #476.
job_tmp="$(mktemp -d -t harmon-init-test-XXXXXX)"
trap 'rm -rf "$job_tmp"' EXIT
TMPDIR="$job_tmp/tmp"
export TMPDIR
mkdir -p "$TMPDIR"

# The render target is a sibling of $TMPDIR, not $TMPDIR itself, so scratch
# dirs created by the tools this script runs never land inside the rendered
# project (where its own validators would see them).
dest="$job_tmp/render"
mkdir -p "$dest"

have() { command -v "$1" >/dev/null 2>&1; }

# GNU timeout, named `gtimeout` when Homebrew's coreutils is installed without
# the gnubin shim. Same resolver as scripts/devcontainer-smoke.sh, but absence
# is not fatal here: that script is an opt-in task, whereas this one runs inside
# `task verify`, so a missing coreutils goes through `required` (skip locally,
# fail in CI) rather than aborting the gate on every macOS box without it.
if have timeout; then
    timeout_bin="timeout"
elif have gtimeout; then
    timeout_bin="gtimeout"
else
    timeout_bin=""
fi

# In CI every tool must be present; locally, missing tools downgrade to a skip.
required() {
    if [ -n "${GITHUB_ACTIONS:-}" ]; then
        echo "FAIL: required tool '$1' is not installed in CI" >&2
        return 1
    fi
    echo "SKIP: '$1' not installed — skipping $2"
    return 0
}

fail=0
err() {
    echo "FAIL: $*" >&2
    fail=1
}

# Required CI runs every `test:*` target through `ci:repo-guards` → `test:suite`
# (#1461; the per-profile "verify <-> CI parity" section below asserts the call),
# so "required CI runs X" means "X is in the suite's plan". Without go-task the
# plan cannot be read: that fails in CI and is an explicit SKIP locally, via
# `required` like every other missing tool here — never a silent pass.
suite_runs() {
    have task || {
        required task "suite membership of $1" || return 1
        return 0
    }
    grep -qF "task: [$1]" <<<"$(task --color=false --dry test:suite 2>&1 || true)"
}

# ── Quiet-but-not-silent command capture (#934) ─────────────────────────────
#
# A rendered-repo gate that can fail with no evidence turns an intermittent
# failure into an unexplainable event: the render lives under $job_tmp and the
# EXIT trap above reaps it, so once this script returns there is nothing left
# to inspect. One local `task ci` run failed inside the rendered repo's
# worktree suite while shepherding PR #932; every re-run passed and the cause
# could not be recovered, because the inner output had gone to /dev/null and
# the render was already gone.
#
# dump_log replays one captured log; run_quiet captures a command and replays
# it only when the command failed, so the success path stays exactly as quiet
# as the bare `>/dev/null 2>&1` it replaces.
dump_log() {
    dl_name="$1"
    dl_status="${2:-}"
    if [ -n "$dl_status" ]; then
        echo "----- captured output: $dl_name (exit $dl_status) -----" >&2
    else
        echo "----- captured output: $dl_name -----" >&2
    fi
    cat "$job_tmp/$dl_name.log" >&2 || true
    echo "----- end: $dl_name -----" >&2
}

# Usage: run_quiet [--in <dir>] <log-name> <cmd>...
# Returns the command's own exit status, so every call site keeps the
# `|| err "..."` shape it had when it discarded the output instead.
run_quiet() {
    rq_dir="."
    if [ "${1:-}" = "--in" ]; then
        rq_dir="$2"
        shift 2
    fi
    rq_name="$1"
    shift
    rq_status=0
    (cd "$rq_dir" && "$@") >"$job_tmp/$rq_name.log" 2>&1 || rq_status=$?
    [ "$rq_status" -eq 0 ] || dump_log "$rq_name" "$rq_status"
    return "$rq_status"
}

check_task_tier() {
    local tier=$1 plan
    if ! plan=$(task --color=false --dry "$tier" 2>&1); then
        printf 'could not read the dry-run plan for task %s\n%s\n' "$tier" "$plan" >&2
        return 1
    fi

    if [ "$tier" = ci ]; then
        grep -qE '^task: \[test:e2e\] \./scripts/e2e-run\.sh --e2e-task[[:blank:]]*$' <<<"$plan" || {
            echo 'task ci does not reach test:e2e — the port-binding tier would gate nothing' >&2
            return 1
        }
        return 0
    fi

    # Exempt only the exact Vitest command. A bare wrapper call defaults to
    # e2e, and either Playwright mode can bind a port.
    plan=$(sed '/^task: \[test\] \.\/scripts\/e2e-run\.sh --vitest-task[[:blank:]]*$/d' <<<"$plan") || return 1
    if grep -qF -- 'scripts/e2e-run.sh' <<<"$plan"; then
        printf 'task %s reaches a browser test mode — the port-free tier must not serve the app\n' "$tier" >&2
        return 1
    fi
}

test_task_tiers() {
    local tier mode
    for tier in ci verify check test; do
        check_task_tier "$tier" || return 1
    done

    expect_tier_failure() {
        local tier=$1 expected=$2 output
        if output=$(check_task_tier "$tier" 2>&1) || ! grep -qF -- "$expected" <<<"$output"; then
            printf 'task %s mutation should fail with %s\n%s\n' "$tier" "$expected" "$output" >&2
            return 1
        fi
    }

    cp Taskfile.yml Taskfile.original.yml || return 1
    sed '/^      - task: test:e2e$/d' Taskfile.original.yml >Taskfile.yml || return 1
    expect_tier_failure ci 'task ci does not reach test:e2e' || return 1
    sed 's/--e2e-task /--a11y-task /' Taskfile.original.yml >Taskfile.yml || return 1
    expect_tier_failure ci 'task ci does not reach test:e2e' || return 1

    for mode in '' '--e2e-task --vitest-task' '--a11y-task --vitest-task'; do
        sed "s/--vitest-task\$/$mode/" Taskfile.original.yml >Taskfile.yml || return 1
        expect_tier_failure test 'task test reaches a browser test mode' || return 1
    done
    sed 's/^      - task: check$/      - task: test:e2e/' Taskfile.original.yml >Taskfile.yml || return 1
    expect_tier_failure verify 'task verify reaches a browser test mode' || return 1
    sed 's/^      - lint$/      - test:a11y/' Taskfile.original.yml >Taskfile.yml || return 1
    expect_tier_failure check 'task check reaches a browser test mode' || return 1
    sed 's/^      - task: check$/      - task: missing-check-for-tier-test/' Taskfile.original.yml >Taskfile.yml || return 1
    expect_tier_failure verify 'could not read the dry-run plan for task verify' || return 1
    mv Taskfile.original.yml Taskfile.yml
}

test_runner_workers() (
    local_dest=$(mktemp -d "$job_tmp/test-workers.XXXXXX") || return 1
    cd "$local_dest" || return 1
    mkdir -p scripts bin node_modules/.bin || return 1
    cp "$dest/Taskfile.yml" . || return 1
    cp "$dest/scripts/e2e-run.sh" "$dest/scripts/e2e-env-guard.sh" scripts/ || return 1
    if [ -d "$dest/taskfiles" ]; then cp -R "$dest/taskfiles" . || return 1; fi
    test_task_tiers || return 1

    # Check offline routing and ceiling application without runner dependencies.
    mkdir -p node_modules/vitest node_modules/playwright/lib/common || return 1
    cat >node_modules/vitest/package.json <<'EOF' || return 1
{"exports":{"./node":"./node.mjs"}}
EOF
    cat >node_modules/vitest/node.mjs <<'EOF' || return 1
import { appendFileSync, readFileSync } from 'node:fs';
const terminalAtImport = process.stdout.isTTY;
export class VitestPackageInstaller {
    async ensureInstalled() {
        if (terminalAtImport || process.stdout.isTTY) throw new Error('Vitest would prompt to install');
    }
}
// Mirror the installed coordinator's two dispatch boundaries without a
// browser or timing assumptions about process startup.
function createPool(ctx) {
    const write = name => appendFileSync(process.env.TEST_WORKER_ARGS, name + '\n');
    const run = async (name) => {
        write(name + ' start');
        await new Promise(resolve => setImmediate(resolve));
        write(name + ' end');
        if (name === 'node' && process.env.TEST_POOL_FAILURE) throw new Error('node dispatch failed');
    };
    const runBrowsers = async () => {
        const parallelPools = ['browser one', 'browser two'].map(name => () => run(name));
        await Promise.all(parallelPools.map((runTests) => runTests()));
    };
    return async (method) => {
        const browserSpecs = ctx.projects.length ? [] : ['browser'];
        const createBrowserPool = () => ({ collectTests: runBrowsers, runTests: runBrowsers });
        let browserPool;
        const promises = [run('node')];
        if (browserSpecs.length) if (browserPool ??= createBrowserPool(ctx), method === "collect") promises.push(browserPool.collectTests(browserSpecs));
        else promises.push(browserPool.runTests(browserSpecs));
        const failed = (await Promise.allSettled(promises)).find(result => result.status === 'rejected');
        if (failed) throw failed.reason;
    };
}
class Vitest {
    constructor(config) {
        this.config = config.test;
        this.version = config.version ?? '4.1.12';
        this.projects = config.projects ?? [];
        this.reportProjectMaxima = config.reportProjectMaxima;
        this.reportProjectOrder = config.reportProjectOrder;
    }
    shouldKeepServer() { return false; }
    close() { this.closed = true; }
    exit() { if (!this.closed) throw new Error('Vitest exited before closing'); }
    async start() {
        appendFileSync(process.env.TEST_WORKER_ARGS, 'vitest workers=' + this.config.maxWorkers + '\n');
        if (this.config.poolOptions) {
            const maxima = Object.values(this.config.poolOptions).map(pool => pool.maxThreads ?? pool.maxForks);
            appendFileSync(process.env.TEST_WORKER_ARGS, 'vitest pool maxima=' + maxima.join(',') + '\n');
        }
        if (this.reportProjectMaxima) {
            const maxima = this.projects.map(project => project.config.maxWorkers ?? 'unset');
            appendFileSync(process.env.TEST_WORKER_ARGS, 'vitest project maxima=' + maxima.join(',') + '\n');
        }
        if (this.reportProjectOrder) {
            const groups = this.projects.map(project => isNativeSerialTail({ project }) ? 'tail' : project.config.sequence.groupOrder);
            appendFileSync(process.env.TEST_WORKER_ARGS, 'vitest project order=' + groups.join(',') + '\n');
        }
        if (process.env.TEST_WORKER_STDIN) appendFileSync(process.env.TEST_WORKER_ARGS, readFileSync(0));
        if (process.env.TEST_MIXED_POOLS) await createPool(this)('run');
    }
}
export async function createVitest(_mode, options) {
    if (options.config !== false) throw new Error('the prototype context would load project config');
    process.env.DEV = '1';
    return new Vitest({});
}
export async function startVitest(_mode, _filters, _options, _viteOverrides, { packageInstaller }) {
    if (process.env.DEV === '1') throw new Error('the prototype context changed the application environment');
    const { default: config } = await import('../../vitest.config.js');
    await packageInstaller.ensureInstalled();
    const vitest = new Vitest(config);
    await vitest.start();
    return vitest;
}
EOF
    printf '#!/bin/sh\nexit 0\n' >node_modules/.bin/vitest || return 1
    cat >node_modules/playwright/package.json <<'EOF' || return 1
{"name":"playwright","exports":{"./package.json":"./package.json"}}
EOF
    cat >node_modules/playwright/lib/common/configLoader.js <<'EOF' || return 1
async function loadConfig() {
    const config = require(process.cwd() + '/playwright.config.cjs');
    return { config, configCLIOverrides: {}, projects: [] };
}
module.exports = { loadConfig, loadConfigFromFile: loadConfig };
EOF
    cat >node_modules/playwright/cli.js <<'EOF' || return 1
#!/usr/bin/env node
const { appendFileSync, readFileSync } = require('node:fs');
async function main() {
    let label = 'playwright';
    if (process.env.DEVFLOW_GATE_WORKERS) {
        const { loadConfigFromFile } = require('./lib/common/configLoader');
        const { config } = await loadConfigFromFile();
        label += ' workers=' + config.workers;
    }
    appendFileSync(process.env.TEST_WORKER_ARGS, [label, ...process.argv.slice(2), ''].join('\n'));
    if (process.env.TEST_WORKER_STDIN) appendFileSync(process.env.TEST_WORKER_ARGS, readFileSync(0));
}
main();
EOF
    ln -s ../playwright/cli.js node_modules/.bin/playwright || return 1
    cat >bin/npx <<'EOF' || return 1
#!/usr/bin/env bash
if [ "$1" = -c ]; then
    npm_config_call="$2" PATH="$PWD/node_modules/.bin:$PATH" exec sh -c "$2"
fi
printf '%s\n' npx "$@" >>"$TEST_WORKER_ARGS"
if [ "$1" = vitest ] && [ -n "${VITEST_MAX_WORKERS:-}" ]; then
    printf 'VITEST_MAX_WORKERS=%s\n' "$VITEST_MAX_WORKERS" >>"$TEST_WORKER_ARGS"
fi
EOF
    chmod +x bin/npx node_modules/.bin/vitest node_modules/playwright/cli.js || return 1
    export PATH="$local_dest/bin:$PATH" TEST_WORKER_ARGS="$local_dest/argv"
    export PLAYWRIGHT_BROWSERS_PATH="$local_dest/browsers"
    unset VITEST_MAX_WORKERS DEV

    check_runner_args() {
        local limit=$1 target=$2 expected=$3
        shift 3
        : >"$TEST_WORKER_ARGS" || return 1
        if ! (
            unset DEVFLOW_GATE_WORKERS
            if [ -n "$limit" ]; then export DEVFLOW_GATE_WORKERS="$limit"; fi
            case "$target" in
            e2e-direct)
                ./scripts/e2e-run.sh "$@"
                ;;
            --*)
                ./scripts/e2e-run.sh "$target" "$@"
                ;;
            *)
                task --color=false "$target" "$@"
                ;;
            esac
        ); then
            return 1
        fi
        if [ "$(cat "$TEST_WORKER_ARGS")" != "$expected" ]; then
            printf '%s with worker limit %s\nExpected:\n%s\nObserved:\n' "$target" "${limit:-unset}" "$expected" >&2
            cat "$TEST_WORKER_ARGS" >&2
            return 1
        fi
    }

    check_runner_args 4 test '' || return 1
    check_runner_args 4 test:e2e '' || return 1
    check_runner_args 4 test:a11y '' || return 1

    printf 'module.exports = { test: { maxWorkers: 8 } };\n' >vitest.config.js || return 1
    printf 'module.exports = { workers: 8 };\n' >playwright.config.cjs || return 1
    export HARMON_NODE_TEST_TASK=a11y
    printf 'HARMON_NODE_TEST_TASK=a11y\n' >.env.local || return 1
    if DEVFLOW_GATE_WORKERS=4 task --color=false test:e2e -- --a11y-task; then
        echo 'test:e2e passed with an unconfigured environment guard' >&2
        return 1
    fi
    [ ! -s "$TEST_WORKER_ARGS" ] || return 1
    printf '#!/usr/bin/env bash\nexit 0\n' >scripts/e2e-env-guard.sh || return 1

    check_runner_args '' test $'npx\nvitest\nrun' || return 1
    VITEST_MAX_WORKERS=8 check_runner_args '' test $'npx\nvitest\nrun\nVITEST_MAX_WORKERS=8' || return 1
    check_runner_args 2 test 'vitest workers=2' || return 1
    local mixed_order=$'vitest workers=1\nnode start\nnode end\nbrowser one start\nbrowser one end\nbrowser two start\nbrowser two end'
    TEST_MIXED_POOLS=1 check_runner_args 1 test "$mixed_order" || return 1
    : >"$TEST_WORKER_ARGS" || return 1
    if invalid_output=$(TEST_MIXED_POOLS=1 TEST_POOL_FAILURE=1 DEVFLOW_GATE_WORKERS=1 ./scripts/e2e-run.sh --vitest-task 2>&1) ||
        ! grep -qF 'node dispatch failed' <<<"$invalid_output" ||
        [ "$(cat "$TEST_WORKER_ARGS")" != "$mixed_order" ]; then
        printf 'Vitest did not preserve the mixed-pool failure and complete browser dispatch\n%s\n' "$invalid_output" >&2
        return 1
    fi
    local_e2e=$'npx\nplaywright\ninstall\nnpx\nplaywright\ntest\n--grep-invert\n@a11y\n--pass-with-no-tests'
    check_runner_args '' test:e2e "$local_e2e"$'\n--project\nDesktop Chromium' -- --project 'Desktop Chromium' || return 1
    check_runner_args '' e2e-direct "$local_e2e" || return 1
    check_runner_args 3 test:e2e $'npx\nplaywright\ninstall\nplaywright workers=3\ntest\n--grep-invert\n@a11y\n--pass-with-no-tests' || return 1
    local literal='a quote '\'' and $(exit 77)'
    check_runner_args 3 e2e-direct $'npx\nplaywright\ninstall\nplaywright workers=3\ntest\n--grep-invert\n@a11y\n--pass-with-no-tests\n--grep\n'"$literal" --grep "$literal" || return 1

    export HARMON_NODE_TEST_TASK=e2e
    check_runner_args '' test:a11y $'playwright\ntest\n--grep\n@a11y' || return 1
    check_runner_args 4 test:a11y $'playwright workers=4\ntest\n--grep\n@a11y' || return 1
    cat >worker-preload.cjs <<'EOF' || return 1
const { deepStrictEqual } = require('node:assert/strict');
if (process.argv[1]?.endsWith('/vitest')) {
    deepStrictEqual(process.argv.slice(2), ['run']);
    process.stdout.isTTY = true;
    if (process.env.TEST_BROWSER_CPUS) {
        require('node:os').availableParallelism = () => Number(process.env.TEST_BROWSER_CPUS);
        require('node:module').syncBuiltinESMExports();
    }
} else if (process.argv[1]?.endsWith('/playwright')) {
    deepStrictEqual(process.argv.slice(2), []);
}
EOF
    NODE_OPTIONS="--require=./worker-preload.cjs" TEST_WORKER_STDIN=1 \
        check_runner_args 2 --vitest-task $'vitest workers=2\nrunner input' <<<"runner input" || return 1
    NODE_OPTIONS="--require=./worker-preload.cjs" TEST_WORKER_STDIN=1 \
        check_runner_args 2 --a11y-task $'playwright workers=2\ntest\n--grep\n@a11y\nrunner input' <<<"runner input" || return 1

    if invalid_output=$(DEVFLOW_GATE_WORKERS=50% task --color=false test:e2e 2>&1) ||
        ! grep -qF 'DEVFLOW_GATE_WORKERS must be a positive integer' <<<"$invalid_output"; then
        printf 'test:e2e did not reject a malformed gate worker count\n%s\n' "$invalid_output" >&2
        return 1
    fi
    chmod -x node_modules/.bin/playwright || return 1
    check_runner_args 4 test:a11y '' || return 1

    cat >vitest.config.js <<'EOF' || return 1
const maximum = Number(process.env.TEST_POOL_MAX);
const selection = process.env.TEST_POOL_SELECTION;
module.exports = {
    version: '3.2.6',
    test: {
        maxWorkers: 8,
        poolOptions: {
            threads: { maxThreads: maximum },
            forks: { maxForks: maximum },
            vmThreads: { maxThreads: maximum },
            vmForks: { maxForks: maximum },
        },
    },
    projects: [{ config: {
        pool: 'forks',
        browser: { enabled: selection !== 'node' },
        poolMatchGlobs: selection === 'globs' ? [
            ['threads/**', 'threads'], ['forks/**', 'forks'],
            ['vmThreads/**', 'vmThreads'], ['vmForks/**', 'vmForks'],
        ] : [],
    } }],
};
EOF
    TEST_POOL_SELECTION=globs TEST_POOL_MAX=8 check_runner_args 2 test $'vitest workers=2\nvitest pool maxima=2,2,2,2' || return 1
    TEST_POOL_SELECTION=globs TEST_POOL_MAX=1 check_runner_args 2 test $'vitest workers=2\nvitest pool maxima=1,1,1,1' || return 1
    TEST_POOL_SELECTION=browser TEST_POOL_MAX=8 check_runner_args 2 test $'vitest workers=2\nvitest pool maxima=8,8,8,8' || return 1
    TEST_POOL_SELECTION=node TEST_POOL_MAX=8 check_runner_args 2 test $'vitest workers=2\nvitest pool maxima=8,2,8,8' || return 1

    cat >vitest.config.js <<'EOF' || return 1
const workerLimit = value => value ? { maxWorkers: Number(value) } : {};
module.exports = {
    version: process.env.TEST_VITEST_VERSION,
    reportProjectMaxima: true,
    test: workerLimit(process.env.TEST_ROOT_WORKERS),
    projects: [{ config: {
        browser: { enabled: true },
        ...workerLimit(process.env.TEST_BROWSER_WORKERS),
    } }],
};
EOF
    export NODE_OPTIONS="--require=./worker-preload.cjs" TEST_BROWSER_CPUS=28
    unset TEST_ROOT_WORKERS TEST_BROWSER_WORKERS
    TEST_VITEST_VERSION=3.2.6 check_runner_args 12 --vitest-task $'vitest workers=12\nvitest project maxima=12' || return 1
    TEST_VITEST_VERSION=3.2.6 check_runner_args 14 --vitest-task $'vitest workers=14\nvitest project maxima=14' || return 1
    TEST_VITEST_VERSION=3.2.6 TEST_BROWSER_WORKERS=1 \
        check_runner_args 14 --vitest-task $'vitest workers=14\nvitest project maxima=1' || return 1
    TEST_VITEST_VERSION=3.2.6 TEST_ROOT_WORKERS=8 \
        check_runner_args 14 --vitest-task $'vitest workers=8\nvitest project maxima=14' || return 1
    TEST_VITEST_VERSION=4.1.12 check_runner_args 14 --vitest-task $'vitest workers=14\nvitest project maxima=unset' || return 1

    cat >vitest.config.js <<'EOF' || return 1
const modern = process.env.TEST_WORKER_COUNT_TAIL === '1';
module.exports = {
    version: modern ? '4.0.18' : '4.0.0',
    reportProjectOrder: true,
    test: { maxWorkers: 4 },
    projects: [
        { config: { isolate: true, fileParallelism: true, sequence: { groupOrder: 0 }, browser: { enabled: true } } },
        { config: { isolate: true, sequence: { groupOrder: 1 } } },
        { config: { isolate: modern, fileParallelism: false, maxWorkers: 1, sequence: { groupOrder: 0 } } },
    ],
};
EOF
    cp node_modules/vitest/node.mjs node_modules/vitest/runner-fixture.mjs || return 1
    cat >>node_modules/vitest/node.mjs <<'EOF' || return 1
function isNativeSerialTail(spec) {
    const order = spec.project.config.sequence.groupOrder;
    return order === 0 && spec.project.config.fileParallelism === false;
}
EOF
    check_runner_args 1 --vitest-task $'vitest workers=1\nvitest project order=0,1,tail' || return 1
    check_runner_args 2 --vitest-task $'vitest workers=2\nvitest project order=0,1,tail' || return 1

    cp node_modules/vitest/runner-fixture.mjs node_modules/vitest/node.mjs || return 1
    cat >>node_modules/vitest/node.mjs <<'EOF' || return 1
function isNativeSerialTail(spec) {
    const { isolate, sequence: { groupOrder: order } } = spec.project.config;
    return isolate === true && order === 0 && spec.project.config.maxWorkers === 1;
}
EOF
    TEST_WORKER_COUNT_TAIL=1 check_runner_args 1 --vitest-task $'vitest workers=1\nvitest project order=1,2,tail' || return 1
    TEST_WORKER_COUNT_TAIL=1 check_runner_args 2 --vitest-task $'vitest workers=2\nvitest project order=0,1,tail' || return 1

    printf 'export const startVitest = () => {};\n' >node_modules/vitest/node.mjs || return 1
    if invalid_output=$(DEVFLOW_GATE_WORKERS=1 ./scripts/e2e-run.sh --vitest-task 2>&1) ||
        ! grep -qF 'DEVFLOW_GATE_WORKERS cannot serialize the installed Vitest coordinator' <<<"$invalid_output"; then
        printf 'Vitest hid the incompatible coordinator error\n%s\n' "$invalid_output" >&2
        return 1
    fi
)

runner_exit() {
    local expected=$1 label=$2 status=0
    shift 2
    if [ -n "$timeout_bin" ]; then
        "$timeout_bin" 15s "$@" >"$label.log" 2>&1 || status=$?
    else
        "$@" >"$label.log" 2>&1 || status=$?
    fi
    if [ "$status" -ne "$expected" ]; then
        cat "$label.log" >&2
        printf '%s exited %s, expected %s\n' "$label" "$status" "$expected" >&2
        return 1
    fi
}

# Use the web-app fixture's installed dependencies without installing browsers.
test_installed_playwright() (
    local deps fixture
    deps=$(cd "$1" && pwd) || return 1
    if [ ! -x "$deps/.bin/playwright" ] || [ ! -f "$deps/@playwright/test/package.json" ]; then
        echo 'Installed Playwright tests need the local @playwright/test package' >&2
        return 1
    fi

    fixture=$(mktemp -d "$job_tmp/installed-playwright.XXXXXX") || return 1
    mkdir -p "$fixture/project/scripts" "$fixture/node_modules/.bin" || return 1
    cd "$fixture/project" || return 1
    cp "$dest/scripts/e2e-run.sh" scripts/ || return 1
    ln -s "$deps" node_modules || return 1
    printf '#!/bin/sh\nexit 0\n' >../node_modules/.bin/ancestor-worker-fixture || return 1
    chmod +x ../node_modules/.bin/ancestor-worker-fixture || return 1
    unset npm_config_call NPM_CONFIG_CALL NPM_CONFIG_OFFLINE EXPECT_NPM_CALL
    export npm_config_offline=false EXPECT_NPM_OFFLINE=false

    printf 'node-options=--require=./preload.cjs\n' >.npmrc || return 1
    cat >preload.cjs <<'EOF' || return 1
if (process.argv[2] === 'test') {
    const { strictEqual } = require('node:assert');
    const { execFileSync } = require('node:child_process');
    const { appendFileSync } = require('node:fs');
    strictEqual(process.env.npm_config_call, process.env.EXPECT_NPM_CALL);
    strictEqual(process.env.npm_config_offline, process.env.EXPECT_NPM_OFFLINE);
    execFileSync(process.execPath, ['-e', '']);
    appendFileSync('preload-ran', 'yes\n');
}
EOF
    cat >playwright.config.cjs <<'EOF' || return 1
const { execFileSync } = require('node:child_process');
execFileSync('npx', ['--no', 'playwright', '--version']);
execFileSync('ancestor-worker-fixture');
module.exports = { testMatch: 'workers.spec.cjs', workers: Number(process.env.PW_FIXTURE_WORKERS ?? 8) };
EOF
    cat >workers.spec.cjs <<'EOF' || return 1
const { test, expect } = require('@playwright/test');
test("name's profile -j1 @a11y", ({}, info) => {
    expect(info.config.workers).toBe(Number(process.env.EXPECT_WORKERS));
    expect(process.env.FORCE_FAILURE).toBeUndefined();
});
EOF

    runner_exit 0 playwright-config env DEVFLOW_GATE_WORKERS=4 PW_FIXTURE_WORKERS=1 EXPECT_WORKERS=1 ./scripts/e2e-run.sh --a11y-task || return 1
    runner_exit 0 playwright-cli-low env npm_config_call= EXPECT_NPM_CALL= npm_config_offline=true EXPECT_NPM_OFFLINE=true \
        DEVFLOW_GATE_WORKERS=4 EXPECT_WORKERS=1 ./scripts/e2e-run.sh --a11y-task -j1 --grep "name's profile" || return 1
    runner_exit 0 playwright-cli-high env DEVFLOW_GATE_WORKERS=2 EXPECT_WORKERS=2 ./scripts/e2e-run.sh --a11y-task --workers 8 --grep -j1 || return 1
    runner_exit 1 playwright-failure env DEVFLOW_GATE_WORKERS=2 EXPECT_WORKERS=2 FORCE_FAILURE=1 ./scripts/e2e-run.sh --a11y-task || return 1
    runner_exit 1 playwright-empty env DEVFLOW_GATE_WORKERS=2 ./scripts/e2e-run.sh --a11y-task --grep 'no matching test' || return 1
    runner_exit 0 playwright-allowed-empty env DEVFLOW_GATE_WORKERS=2 ./scripts/e2e-run.sh --a11y-task --grep 'no matching test' --pass-with-no-tests || return 1
    [ "$(wc -l <preload-ran | tr -d '[:space:]')" = 6 ] || return 1

    # Reproduce a relocated pnpm shim whose install-time path is stale.
    unlink node_modules || return 1
    mkdir -p node_modules/.bin node_modules/@playwright || return 1
    ln -s "$deps/@playwright/test" node_modules/@playwright/test || return 1
    cat >node_modules/.bin/playwright <<'EOF' || return 1
#!/bin/sh
basedir=$(dirname "$0")
exec node "$basedir/../@playwright/test/cli.js" "$@"
EOF
    printf '# cmd-shim-target=%s/before-move/node_modules/@playwright/test/cli.js\n' "$fixture" >>node_modules/.bin/playwright || return 1
    chmod +x node_modules/.bin/playwright || return 1
    unset NODE_PATH DEVFLOW_GATE_WORKERS
    runner_exit 0 playwright-relocated-native env PATH="$fixture/node_modules/.bin:$PATH" \
        EXPECT_WORKERS=8 ./scripts/e2e-run.sh --a11y-task || return 1
    runner_exit 0 playwright-relocated-admitted env DEVFLOW_GATE_WORKERS=2 EXPECT_WORKERS=2 ./scripts/e2e-run.sh --a11y-task
)

# Exercise the real legacy compiler fan-out when Vitest and TypeScript are installed.
test_installed_legacy_typecheck() (
    local deps=$1 fixture project
    fixture=$(mktemp -d "$job_tmp/installed-typecheck.XXXXXX") || return 1
    cd "$fixture" || return 1
    mkdir -p scripts node_modules/.bin a b || return 1
    cp "$dest/scripts/e2e-run.sh" scripts/ || return 1
    ln -s "$deps/vitest" node_modules/vitest || return 1
    ln -s "$deps/typescript" node_modules/typescript || return 1
    ln -s ../vitest/vitest.mjs node_modules/.bin/vitest || return 1
    ln -s ../typescript/bin/tsc node_modules/.bin/tsc || return 1
    printf '%s\n' '{"type":"module"}' >package.json || return 1
    printf '%s\n' 'export default { test: { maxWorkers: 4, minWorkers: 1, typecheck: { enabled: true, only: true } } };' >vitest.config.js || return 1
    cat >vitest.workspace.js <<'EOF' || return 1
export default ['a', 'b'].map(name => ({ test: {
    name, root: './' + name, typecheck: { enabled: true, only: true },
} }));
EOF
    for project in a b; do
        printf '%s\n' '{"compilerOptions":{"target":"ES2022","module":"ESNext","moduleResolution":"bundler","skipLibCheck":true},"include":["*.ts"]}' >"$project/tsconfig.json" || return 1
        printf "import { test, expectTypeOf } from 'vitest'; test('%s', () => expectTypeOf(1).toBeNumber());\n" "$project" >"$project/types.test-d.ts" || return 1
    done
    cat >compiler-trace.cjs <<'EOF' || return 1
if (process.argv[1]?.endsWith('/tsc')) {
    const { appendFileSync } = require('node:fs');
    const trace = delta => appendFileSync(process.env.COMPILER_TRACE, Date.now() + ' ' + delta + '\n');
    trace(1);
    process.on('exit', () => trace(-1));
}
EOF
    runner_exit 0 typecheck env DEVFLOW_GATE_WORKERS=1 NODE_OPTIONS="--require=$fixture/compiler-trace.cjs" \
        COMPILER_TRACE="$fixture/compiler.trace" ./scripts/e2e-run.sh --vitest-task || return 1
    if ! grep -qF '2 passed' typecheck.log ||
        ! sort -nk1,1 -k2,2 compiler.trace | awk '{active += $2; if ($2 == 1) started++; if (active > 1) overlapped = 1}
            END { exit(started != 2 || active != 0 || overlapped) }'; then
        cat typecheck.log compiler.trace >&2
        return 1
    fi
)

# Vitest is optional because the ordinary web fixtures do not install it.
test_installed_vitest() (
    local deps fixture
    deps=$(cd "$1" && pwd) || return 1
    if [ -z "$timeout_bin" ] || [ ! -x "$deps/.bin/vitest" ]; then
        echo 'Installed Vitest tests need timeout and a local Vitest executable' >&2
        return 1
    fi

    local vitest_major
    vitest_major=$(node -p "require(process.argv[1]).version.split('.')[0]" "$deps/vitest/package.json") || return 1
    if [ "$vitest_major" -lt 4 ] && [ -x "$deps/.bin/tsc" ]; then
        test_installed_legacy_typecheck "$deps"
        return $?
    fi

    fixture=$(mktemp -d "$job_tmp/installed-vitest.XXXXXX") || return 1
    mkdir -p "$fixture/project/scripts" "$fixture/project/node_modules/.bin" "$fixture/node_modules/.bin" || return 1
    cd "$fixture/project" || return 1
    cp "$dest/scripts/e2e-run.sh" scripts/ || return 1
    # pnpm installs a shell shim beside the package symlink.
    cat >node_modules/.bin/vitest <<'EOF' || return 1
#!/bin/sh
exec node "$(dirname "$0")/../vitest/vitest.mjs" "$@"
EOF
    chmod +x node_modules/.bin/vitest || return 1
    ln -s "$deps/vitest" node_modules/vitest || return 1
    printf '#!/bin/sh\nexit 0\n' >node_modules/.bin/local-worker-fixture || return 1
    printf '#!/bin/sh\nexit 0\n' >../node_modules/.bin/ancestor-worker-fixture || return 1
    chmod +x node_modules/.bin/local-worker-fixture ../node_modules/.bin/ancestor-worker-fixture || return 1
    unset DEVFLOW_GATE_WORKERS VITEST_MAX_WORKERS npm_config_call NPM_CONFIG_CALL NPM_CONFIG_OFFLINE EXPECT_NPM_CALL NODE_ENV
    export npm_config_offline=false EXPECT_NPM_OFFLINE=false

    cat >npm-env-fixture.mjs <<'EOF' || return 1
import { strictEqual } from 'node:assert';
strictEqual(process.env.npm_config_call, process.env.EXPECT_NPM_CALL);
strictEqual(process.env.npm_config_offline, process.env.EXPECT_NPM_OFFLINE);
EOF
    cat >slow-teardown.mjs <<'EOF' || return 1
import { appendFileSync } from 'node:fs';
export default function setup() {
    return async () => {
        appendFileSync('teardown-status', 'started\n');
        await new Promise(resolve => setTimeout(resolve, 1200));
        appendFileSync('teardown-status', 'complete\n');
    };
}
EOF
    cat >vitest.config.mts <<'EOF' || return 1
import './npm-env-fixture.mjs';
import { strictEqual } from 'node:assert';
import { execFileSync } from 'node:child_process';
import { appendFileSync } from 'node:fs';
import { BaseSequencer } from 'vitest/node';

class LateSequencer extends BaseSequencer {
    sort(files) {
        appendFileSync('late-sequence', 'selected\n');
        return super.sort(files);
    }
}

execFileSync('npx', ['--no', 'vitest', '--version']);
execFileSync('local-worker-fixture');
execFileSync('ancestor-worker-fixture');
const plugins = [];
if (process.env.LATE_SEQUENCE) {
    strictEqual(process.env.NODE_ENV, 'test');
    appendFileSync('late-config', 'loaded\n');
    plugins.push({
        name: 'select-sequencer-late',
        config: { order: 'post', handler: () => ({ test: { sequence: { sequencer: LateSequencer } } }) },
    });
}
export default { plugins, test: {
    name: 'root',
    setupFiles: ['npm-env-fixture.mjs'],
    globalSetup: process.env.SLOW_TEARDOWN ? ['slow-teardown.mjs'] : undefined,
    teardownTimeout: 400,
    passWithNoTests: process.env.ALLOW_EMPTY === '1',
    include: [process.env.EMPTY ? 'missing.test.mjs' : 'root-*.test.mjs'],
    ...(process.env.LOWER ? { maxWorkers: 1, pool: 'forks', poolOptions: { threads: { maxThreads: 8 } } } : {}),
    ...(process.env.PROJECT_LIMITS ? { maxWorkers: 8 } : {}),
    projects: process.env.EMPTY || process.env.SLOW_TEARDOWN ? undefined : [
        './vitest.config.mts',
        { test: { name: 'peer', include: ['peer.test.mjs'], ...(process.env.PROJECT_LIMITS ? { maxWorkers: 8 } : {}) } },
        { test: { name: 'one', include: ['one.test.mjs'], sequence: { groupOrder: 1 } } },
        { test: { name: 'negative', include: ['negative.test.mjs'], sequence: { groupOrder: -1 }, maxWorkers: 1 } },
        ...(process.env.PROJECT_LIMITS ? [
            { test: { name: 'lower', include: ['lower-*.test.mjs'], sequence: { groupOrder: 2 }, maxWorkers: 1 } },
        ] : []),
    ],
    ...(process.env.DOT_REPORTER ? { [process.env.DOT_REPORTER]: 'dot' } : {
        reporters: [{ onInit() { if (process.env.LINGER) setInterval(() => {}, 1000); } }],
    }),
} };
EOF
    cat >peer.test.mjs <<'EOF' || return 1
import { appendFileSync } from 'node:fs';
import { expect, test } from 'vitest';
test('first group', () => {
    appendFileSync('project-order', 'zero\n');
    appendFileSync('worker-slots', `${process.env.VITEST_POOL_ID}\n`);
    expect(process.env.FORCE_FAILURE).toBeUndefined();
});
EOF
    for file in root-{1,2,3,4}.test.mjs; do
        cp peer.test.mjs "$file" || return 1
    done
    cat >one.test.mjs <<'EOF' || return 1
import { appendFileSync } from 'node:fs';
import { test } from 'vitest';
test('second group', () => appendFileSync('project-order', 'one\n'));
EOF
    cat >negative.test.mjs <<'EOF' || return 1
import { test } from 'vitest';
test('negative order stays unscheduled', () => { throw new Error('negative group was scheduled'); });
EOF
    cat >lower-1.test.mjs <<'EOF' || return 1
import { appendFileSync } from 'node:fs';
import { expect, test } from 'vitest';
test('lower explicit project limit', () => {
    expect(process.env.VITEST_POOL_ID).toBe('1');
    appendFileSync('lower-project', 'one\n');
});
EOF
    cp lower-1.test.mjs lower-2.test.mjs || return 1

    check_worker_slots() {
        local limit=$1 expected=$2 actual
        shift 2
        : >project-order && : >worker-slots || return 1
        runner_exit 0 "vitest-$limit-${expected//,/-}" env DEVFLOW_GATE_WORKERS="$limit" "$@" ./scripts/e2e-run.sh --vitest-task || return 1
        actual=$(sort -nu worker-slots | paste -sd, -) || return 1
        if [ "$actual" != "$expected" ] || [ "$(wc -l <worker-slots | tr -d '[:space:]')" != 5 ]; then
            printf 'Vitest admission %s expected five files in slots %s, observed:\n' "$limit" "$expected" >&2
            cat worker-slots >&2
            return 1
        fi
    }

    check_worker_slots 1 1 LINGER=1 || return 1
    if [ "$(cat project-order)" != $'zero\nzero\nzero\nzero\nzero\none' ] || ! grep -qF 'close timed out after 400ms' vitest-1-1.log; then
        cat project-order vitest-1-1.log >&2
        echo 'Vitest did not retain project order and bounded shutdown' >&2
        return 1
    fi
    check_worker_slots 2 1,2 VITEST_MAX_WORKERS=8 || return 1
    check_worker_slots 3 1,2,3 VITEST_MAX_WORKERS=8 || return 1
    check_worker_slots 2 1 LOWER=1 npm_config_call= EXPECT_NPM_CALL= npm_config_offline=true EXPECT_NPM_OFFLINE=true || return 1
    check_worker_slots 2 1,2 PROJECT_LIMITS=1 || return 1
    [ "$(cat lower-project)" = $'one\none' ] || return 1
    check_worker_slots 2 1,2 PROJECT_LIMITS=1 LATE_SEQUENCE=1 || return 1
    grep -qxF 'selected' late-sequence || return 1
    [ "$(cat late-config)" = loaded ] || return 1
    for reporter in reporter reporters; do
        check_worker_slots 2 1,2 VITEST_MAX_WORKERS=8 DOT_REPORTER="$reporter" || return 1
    done
    runner_exit 0 vitest-slow-teardown env DEVFLOW_GATE_WORKERS=2 SLOW_TEARDOWN=1 ./scripts/e2e-run.sh --vitest-task || return 1
    if [ "$(cat teardown-status)" != $'started\ncomplete' ]; then
        cat vitest-slow-teardown.log >&2
        echo 'Vitest exited before global teardown completed' >&2
        return 1
    fi
    runner_exit 1 vitest-failure env DEVFLOW_GATE_WORKERS=2 FORCE_FAILURE=1 LINGER=1 ./scripts/e2e-run.sh --vitest-task || return 1
    runner_exit 1 vitest-empty env DEVFLOW_GATE_WORKERS=2 EMPTY=1 ./scripts/e2e-run.sh --vitest-task || return 1
    runner_exit 0 vitest-allowed-empty env DEVFLOW_GATE_WORKERS=2 EMPTY=1 ALLOW_EMPTY=1 ./scripts/e2e-run.sh --vitest-task || return 1

    cat >vitest.config.mts <<'EOF' || return 1
export default { test: { environment: 'devflow-missing-fixture', include: ['node-only.test.mjs'] } };
EOF
    cat >node-only.test.mjs <<'EOF' || return 1
// @vitest-environment node
import { test } from 'vitest';
test('a passing Node test cannot mask a missing configured environment', () => {});
EOF
    unset VITEST_SKIP_INSTALL_CHECKS
    for limit in '' 2; do
        runner_exit 1 "vitest-missing-env-${limit:-native}" env CI=true DEVFLOW_GATE_WORKERS="$limit" \
            ./scripts/e2e-run.sh --vitest-task || return 1
        if ! grep -F 'MISSING DEPENDENCY' "vitest-missing-env-${limit:-native}.log" |
            grep -qF 'vitest-environment-devflow-missing-fixture'; then
            cat "vitest-missing-env-${limit:-native}.log" >&2
            return 1
        fi
    done

    cat >vitest.config.mts <<'EOF' || return 1
export default { test: {
    include: process.argv.includes('run') ? ['node-only.test.mjs', 'integration.test.mjs'] : ['node-only.test.mjs'],
} };
EOF
    cat >integration.test.mjs <<'EOF' || return 1
import { test } from 'vitest';
test('integration selected by run argv', () => { throw new Error('run argv integration sentinel'); });
EOF
    for limit in '' 2; do
        local log="vitest-run-argv-${limit:-native}"
        runner_exit 1 "$log" env DEVFLOW_GATE_WORKERS="$limit" ./scripts/e2e-run.sh --vitest-task || return 1
        if ! grep -qF 'run argv integration sentinel' "$log.log"; then
            cat "$log.log" >&2
            return 1
        fi
    done
)

# copier itself is not optional here, unlike the tools gated behind
# required() above: this script IS the template-render gate, so a local skip
# would report `task verify` green while rendering nothing. copier is now
# preinstalled in the devcontainer image and installed by `task install` on
# every other host (scripts/install-copier.sh), so there is no supported
# environment where it is legitimately absent — fail loudly instead of
# silently skipping the thing the rest of this script depends on. See #921.
if ! have copier; then
    # `task install` is the only remedy correct on every host: it installs the
    # Brewfile's copier under Homebrew and the pinned uv one otherwise
    # (scripts/install-copier.sh no-ops under brew by design, so naming it
    # directly would silently do nothing on a Mac). Deliberately NOT a bare
    # `uv tool install copier`: that resolves to whatever is latest, so
    # following the advice would satisfy this check and then run the render
    # gates on an unreviewed version, defeating the pin this repo just added.
    echo "FAIL: copier not found — run 'task install'" >&2
    exit 1
fi

# Exercise the owner/answer combinations independently of the large rendered
# profiles. The fixture contains the real copier.yml, the two ruleset
# templates and the four issue forms, so Copier renders precisely the files
# under test. It intentionally has no Git metadata: `--vcs-ref=HEAD` is used
# only for Git-backed sources, where it prevents rendering a stale tag.
#
# Three owner cases, because the owner KIND and the author/owner inequality
# are separate facts (#872): `user` (the author's own account), `org` (an
# organization, left to the github_owner_kind default so the derivation an
# existing repository relies on is what renders), and `user-other` (a personal
# account that is not the author's, which only an explicit
# github_owner_kind=user renders correctly).
run_ruleset_matrix() {
    local matrix_source="$job_tmp/ruleset-matrix-source"
    local owner_case github_org answer_case render_dir ruleset_file baseline_file golden_file actual_block
    local form_triple form form_rest form_type form_label form_file
    local issue_fields_script issue_fields_template
    mkdir -p "$matrix_source/template/.github/ISSUE_TEMPLATE" "$matrix_source/template/scripts"
    cp "$repo_root/copier.yml" "$matrix_source/copier.yml"
    cp "$repo_root/template/.github/[% if use_foreman %]Tag Protection Ruleset - Version Tag Creation.json[% endif %].jinja" \
        "$matrix_source/template/.github/[% if use_foreman %]Tag Protection Ruleset - Version Tag Creation.json[% endif %].jinja"
    cp "$repo_root/template/.github/Branch Protection Ruleset - Protect Main.json.jinja" "$matrix_source/template/.github/"
    for form in bug feature task research; do
        cp "$repo_root/template/.github/ISSUE_TEMPLATE/$form.yml.jinja" "$matrix_source/template/.github/ISSUE_TEMPLATE/"
    done
    for issue_fields_script in setup-github-issue-fields.sh test-setup-github-issue-fields.sh; do
        issue_fields_template="[% if project_management == 'github' and github_owner_kind == 'organization' %]${issue_fields_script}[% endif %]"
        cp "$repo_root/template/scripts/$issue_fields_template" "$matrix_source/template/scripts/$issue_fields_template"
    done

    for owner_case in user org user-other; do
        case "$owner_case" in
        user) github_org=evanharmon1 ;;
        org) github_org=test-org ;;
        user-other) github_org=someone-else ;;
        esac
        baseline_file=""
        golden_file="$job_tmp/ruleset-$owner_case-bypass.golden"
        case "$owner_case" in
        user | user-other)
            cat >"$golden_file" <<'GOLDEN'
  "bypass_actors": [
    {
      "actor_id": 5,
      "actor_type": "RepositoryRole",
      "bypass_mode": "always"
    }
  ]
GOLDEN
            ;;
        org)
            cat >"$golden_file" <<'GOLDEN'
  "bypass_actors": [
    {
      "actor_id": null,
      "actor_type": "OrganizationAdmin",
      "bypass_mode": "always"
    }
  ]
GOLDEN
            ;;
        esac

        for answer_case in baseline empty set; do
            render_dir="$job_tmp/ruleset-$owner_case-$answer_case"
            local copier_args=(
                --trust
                --skip-tasks
                --defaults
                --data "project_name=Integration Bypass Matrix"
                --data "author_git_provider_username=evanharmon1"
                --data "github_org=$github_org"
                --data use_foreman=true
                --data project_management=github
            )
            # Only the personal account that is not the author's states its
            # kind; `user` and `org` render the default.
            if [ "$owner_case" = user-other ]; then
                copier_args+=(--data github_owner_kind=user)
            fi
            case "$answer_case" in
            empty) copier_args+=(--data ci_app_integration_id=) ;;
            set) copier_args+=(--data ci_app_integration_id=4109947 --data merge_queue_available=true) ;;
            esac

            if ! run_quiet "ruleset-$owner_case-$answer_case-render" copier copy \
                "${copier_args[@]}" "$matrix_source" "$render_dir"; then
                err "Copier failed for the $owner_case/$answer_case Creation ruleset matrix case"
                return 1
            fi

            local expected_queue=0
            if [ "$owner_case" = org ] && [ "$answer_case" = set ]; then expected_queue=1; fi
            if ! jq -e --argjson expected "$expected_queue" \
                '[.rules[] | select(.type == "merge_queue")] | length == $expected' \
                "$render_dir/.github/Branch Protection Ruleset - Protect Main.json" >/dev/null; then
                err "merge_queue rule count mismatch for $owner_case/$answer_case"
                return 1
            fi

            # Native issue types exist only on organizations, and the
            # work-type label is the personal-owner carrier: exactly one of
            # the two per form, chosen by the owner kind (#872).
            for form_triple in "bug:Bug:bug" "feature:Feature:feature" "task:Task:task" "research:Research:research"; do
                form="${form_triple%%:*}"
                form_rest="${form_triple#*:}"
                form_type="${form_rest%%:*}"
                form_label="${form_rest#*:}"
                form_file="$render_dir/.github/ISSUE_TEMPLATE/$form.yml"
                [ -f "$form_file" ] || {
                    err "$form.yml missing from the $owner_case/$answer_case matrix render"
                    return 1
                }
                grep -qx '  - needs-triage' "$form_file" || {
                    err "$form.yml lacks needs-triage for $owner_case/$answer_case"
                    return 1
                }
                if [ "$owner_case" = org ]; then
                    grep -qx "type: $form_type" "$form_file" || {
                        err "$form.yml lacks 'type: $form_type' for an organization owner ($answer_case)"
                        return 1
                    }
                    if grep -qx "  - $form_label" "$form_file"; then
                        err "$form.yml applies the $form_label work-type label for an organization owner ($answer_case)"
                        return 1
                    fi
                else
                    if grep -q '^type:' "$form_file"; then
                        err "$form.yml has a type: key for the personal owner case $owner_case/$answer_case (organization-only)"
                        return 1
                    fi
                    grep -qx "  - $form_label" "$form_file" || {
                        err "$form.yml lacks the $form_label work-type label for the personal owner case $owner_case/$answer_case"
                        return 1
                    }
                fi
            done

            # Issue fields exist only on organizations, so the setup script and
            # its test render for the organization owner alone (#872).
            for issue_fields_script in setup-github-issue-fields.sh test-setup-github-issue-fields.sh; do
                if [ "$owner_case" = org ]; then
                    [ -f "$render_dir/scripts/$issue_fields_script" ] || {
                        err "scripts/$issue_fields_script missing for an organization owner ($answer_case)"
                        return 1
                    }
                elif [ -e "$render_dir/scripts/$issue_fields_script" ]; then
                    err "organization-only scripts/$issue_fields_script rendered for the personal owner case $owner_case/$answer_case"
                    return 1
                fi
            done

            ruleset_file="$render_dir/.github/Tag Protection Ruleset - Version Tag Creation.json"
            [ -f "$ruleset_file" ] || {
                err "Creation ruleset missing from the $owner_case/$answer_case matrix render"
                return 1
            }
            actual_block="$job_tmp/ruleset-$owner_case-$answer_case-bypass.actual"
            sed -n '/^  "bypass_actors": \[$/,/^  \]$/p' "$ruleset_file" >"$actual_block"

            if have npx; then
                if ! run_quiet --in "$render_dir" "ruleset-$owner_case-$answer_case-prettier" \
                    env "NPM_CONFIG_CACHE=$job_tmp/npm-cache" npx --yes prettier@3 \
                    --no-config --single-quote --no-semi --trailing-comma none \
                    --print-width 100 --check "$ruleset_file"; then
                    err "Creation ruleset is not Prettier-clean for $owner_case/$answer_case"
                    return 1
                fi
            else
                required npx "Creation ruleset Prettier check" || {
                    fail=1
                    return 1
                }
            fi

            case "$answer_case" in
            baseline)
                baseline_file="$ruleset_file"
                jq -e '[.bypass_actors[] | select(.actor_type == "Integration")] | length == 0' \
                    "$ruleset_file" >/dev/null || {
                        err "$owner_case no-answer baseline unexpectedly has an Integration actor"
                        return 1
                    }
                if ! cmp -s "$golden_file" "$actual_block"; then
                    diff -u "$golden_file" "$actual_block" >&2 || true
                    err "$owner_case no-answer bypass block differs from the pre-PR golden bytes"
                    return 1
                fi
                ;;
            empty)
                if ! cmp -s "$golden_file" "$actual_block"; then
                    diff -u "$golden_file" "$actual_block" >&2 || true
                    err "$owner_case empty-answer bypass block differs from the pre-PR golden bytes"
                    return 1
                fi
                ;;
            set)
                if ! jq --slurpfile baseline "$baseline_file" -e '
                    ([.bypass_actors[] | select(.actor_type == "Integration")]) ==
                      [{"actor_id": 4109947, "actor_type": "Integration", "bypass_mode": "always"}]
                    and
                    ([.bypass_actors[] | select(.actor_type != "Integration")]) ==
                      $baseline[0].bypass_actors
                ' "$ruleset_file" >/dev/null; then
                    err "$owner_case set answer did not add exactly one Integration actor to its baseline"
                    return 1
                fi
                ;;
            esac
        done
    done

    local invalid_id invalid_dest invalid_log
    local invalid_args=(
        --trust
        --skip-tasks
        --defaults
        --data "project_name=Integration Bypass Matrix"
        --data author_git_provider_username=evanharmon1
        --data github_org=evanharmon1
        --data use_foreman=true
    )
    for invalid_id in 0 0123; do
        invalid_dest="$job_tmp/ruleset-invalid-id-$invalid_id"
        invalid_log="$job_tmp/ruleset-invalid-id-$invalid_id.log"
        if copier copy "${invalid_args[@]}" --data "ci_app_integration_id=$invalid_id" \
            "$matrix_source" "$invalid_dest" >"$invalid_log" 2>&1; then
            err "non-positive or leading-zero ci_app_integration_id '$invalid_id' was accepted"
            return 1
        elif ! grep -Fq 'CI APP INTEGRATION ID must be a positive integer' "$invalid_log"; then
            cat "$invalid_log" >&2
            err "invalid ci_app_integration_id '$invalid_id' failed without the expected validation message"
            return 1
        fi
    done

    # The templates compare github_owner_kind to the literal `organization`,
    # so a near-miss (`org`, `Organization`) must be refused, never rendered
    # as a personal owner.
    local invalid_kind invalid_kind_log
    for invalid_kind in org Organization; do
        invalid_kind_log="$job_tmp/ruleset-invalid-owner-kind-$invalid_kind.log"
        if copier copy "${invalid_args[@]}" --data github_org=test-org \
            --data "github_owner_kind=$invalid_kind" \
            "$matrix_source" "$job_tmp/ruleset-invalid-owner-kind-$invalid_kind" >"$invalid_kind_log" 2>&1; then
            err "github_owner_kind '$invalid_kind' was accepted (only organization and user are choices)"
            return 1
        elif ! grep -Fq "Invalid choice for 'github_owner_kind'" "$invalid_kind_log"; then
            cat "$invalid_kind_log" >&2
            err "invalid github_owner_kind '$invalid_kind' failed without the expected choice error"
            return 1
        fi
    done

    local trimmed_dest="$job_tmp/ruleset-trimmed-id"
    local trimmed_file="$trimmed_dest/.github/Tag Protection Ruleset - Version Tag Creation.json"
    local trimmed_args=(
        --trust
        --skip-tasks
        --defaults
        --data "project_name=Integration Bypass Matrix"
        --data author_git_provider_username=evanharmon1
        --data github_org=evanharmon1
        --data use_foreman=true
        --data "ci_app_integration_id= 12 "
    )
    if ! run_quiet ruleset-trimmed-id-render copier copy \
        "${trimmed_args[@]}" "$matrix_source" "$trimmed_dest"; then
        err "Copier rejected a whitespace-padded positive ci_app_integration_id"
        return 1
    fi
    jq -e '[.bypass_actors[] | select(.actor_type == "Integration" and .actor_id == 12 and .bypass_mode == "always")] | length == 1' \
        "$trimmed_file" >/dev/null || {
            err "whitespace-padded ci_app_integration_id did not render as numeric Integration actor 12"
            return 1
        }
}

# Answers shared by every profile. Side-effectful answers are forced off so
# this is safe to run anywhere (no gh repo create, no iCloud moves). The meta
# profile re-enables bunch/obsidian but renders with --skip-tasks.
data_args=(
    --data project_name="Smoke Test"
    --data project_description="Generated by test-template.sh (${profile})"
    --data github_remote_create=false
    --data github_release_init=false
    --data run_task_install=false
)
if [ "$profile" != "meta" ]; then
    data_args+=(
        --data bunch_add=false
        --data obsidian_project_add=false
    )
fi

copier_flags=()
case "$profile" in
minimal)
    # Exercise the release-please OFF branch: use_release_please defaults on,
    # so every other profile already covers the ON branch + its
    # conditionally-named release-please files.
    data_args+=(--data use_release_please=false)
    # Greptile is independent of local Codex review; full covers both on.
    data_args+=(--data use_greptile=true --data use_codex_review=false)
    # Exercise the skills-sync OFF branch too (default on -> every other profile
    # covers the ON branch + its conditionally-named files).
    data_args+=(--data use_skills_sync=false)
    # Exercise the devcontainer OFF branch (default on -> every other profile
    # covers the ON branch; full also sets it explicitly).
    data_args+=(--data devcontainer=false)
    # The GitHub project-management doc on a PERSONAL account with foreman,
    # release-please, skills-sync and devcontainer all OFF. `full` is the only
    # other profile that renders that document and it turns every one of those
    # ON, so without this the doc's OFF branches — the foreman label rows, the
    # autorelease row, the claim-release references, the bot-account
    # paragraph — would never be rendered by anything.
    data_args+=(--data project_management=github)
    ;;
web)
    data_args+=(--data project_type=web-astro --data site_url=https://Docs.example.org/)
    # The notification answers: minimal keeps both off, the other profiles hold
    # each channel, Pushover with a channel, and Pushover without one (§ 9d4c).
    data_args+=(--data notification_channel=discord)
    ;;
webapp)
    data_args+=(--data project_type=web-app)
    data_args+=(--data use_pushover=true)
    # A PERSONAL owner that is not the author's own account (#872): the one
    # setup the author/owner inequality misreads as an organization. Every
    # other personal profile owns the repo as the author, and `full` is the
    # organization, so this is the only full render where github_owner_kind
    # and the inequality disagree; § 9d-owner-kind asserts which one each
    # site follows.
    data_args+=(--data github_org=someone-else --data github_owner_kind=user)
    ;;
iac)
    data_args+=(--data project_type=iac)
    # Exercise Foreman with the new optional App ID left empty; the ruleset
    # must retain its old admin-only bypass output in this profile.
    data_args+=(--data use_foreman=true)
    # CodeRabbit's opt-in automatic trigger. `full` covers the default
    # (on-request), so between them both trigger choices render (#1908).
    data_args+=(--data use_coderabbit=true --data coderabbit_review_trigger=automatic)
    data_args+=(--data notification_channel=telegram)
    ;;
full)
    # Maximize conditional coverage: web tooling + terraform + ansible +
    # devcontainer + self-hosted runner labels (exercises actionlint config)
    # + an org owner != author (renders project-automation.yml, the org
    # branches of the claude workflows)
    # + the GitHub project-management doc (docs/project-management.md).
    data_args+=(
        --data project_type=web-astro
        --data include_terraform=true
        --data include_ansible=true
        --data devcontainer=true
        --data use_statusline_pr_lookup=true
        # tailscale_required defaults OFF (it makes the dev profile unable to
        # start without a Tailscale account), so every other profile covers the
        # OFF branch and this is the only place its ON branch — the dev
        # profile's DEVCONTAINER_TAILSCALE marker and the guide's required-key
        # prose — is ever rendered.
        --data tailscale_required=true
        --data ci_runner=self-hosted
        --data github_org=test-org
        --data merge_queue_available=true
        --data claude_authorized_members="evanharmon1,reviewer-a,reviewer-b"
        --data trusted_orchestrator_actor_ids="37220977,269859446"
        --data project_management=github
        --data snyk_scan_schedule=weekly
        --data release_content_paths="src docs"
        --data use_codex_review=true
        --data use_codex_cloud_review=true
        --data use_claude_review=true
        --data claude_review_actor_id=295644852
        --data 'claude_review_actor_login=evanharmon1-ci[bot]'
        --data use_coderabbit=true
        --data use_greptile=true
        --data notification_channel=slack
        --data use_pushover=true
        --data use_gemini_code_assist=true
        --data use_antigravity_cli=true
        --data use_copilot_cli=true
        --data use_alternative_claude_providers=true
        # use_fly_sprites defaults OFF (Sprites need a paid Fly.io org), so this
        # is the only profile that renders sprites/; every other one proves the
        # default renders none of it (#1411).
        --data use_fly_sprites=true
        --data devcontainer_coder_folder_uri="vscode-remote://dev-container+7b22686f737450617468223a222f7372762f636f6465722f736d6f6b652d74657374222c22636f6e66696746696c65223a7b2270617468223a222f7372762f636f6465722f736d6f6b652d746573742f2e646576636f6e7461696e65722f6465762f646576636f6e7461696e65722e6a736f6e227d7d@ssh-remote+coder.dev/workspaces/smoke-test"
        --data use_foreman=true
        --data ci_app_integration_id=4109947
        --data foreman_additional_trusted_actors="AdmiralFraggle,review-app[bot]"
    )
    ;;
meta)
    # Covers conditionally-named files the other profiles leave disabled:
    # the Bunch + Obsidian .meta notes, license=private, the web-app
    # (tsc --noEmit) branch, and the Linear project-management doc stub.
    # --skip-tasks because the bunch/obsidian _tasks move files into iCloud /
    # the Obsidian vault — real side effects.
    data_args+=(
        --data project_type=web-app
        --data license=private
        --data bunch_add=true
        --data obsidian_project_add=true
        --data project_management=linear
        --data notification_channel=discord
        --data use_pushover=true
        --data snyk_scan_schedule=daily
        --data use_codeql=false
        --data use_codex_review=true
    )
    copier_flags+=(--skip-tasks)
    ;;
*)
    echo "Unknown profile: ${profile}" >&2
    exit 2
    ;;
esac

if [ "$validation_scope" = "render-only" ]; then
    # A caller-supplied source must not inherit permission to run Copier extensions.
    printf '{}\n' >"$job_tmp/copier-settings.yml"
    COPIER_SETTINGS_PATH="$job_tmp/copier-settings.yml" \
        copier copy --quiet --defaults --vcs-ref=HEAD --skip-tasks "${data_args[@]}" "$4" "$3"
    exit 0
fi

if [ "$validation_scope" = "ruleset-matrix" ]; then
    run_ruleset_matrix || fail=1
    [ "$fail" -eq 0 ] || exit 1
    echo "Creation ruleset owner/answer matrix passed"
    exit 0
fi

if [ -n "$(git -C "$repo_root" status --porcelain)" ]; then
    echo "NOTE: dirty working tree — copier will include dirty/untracked changes (DirtyLocalWarning)."
fi

if [ "$validation_scope" = test-workers ]; then copier_flags+=(--quiet --skip-tasks); fi
echo "Rendering profile '${profile}' into ${dest}"
copier copy --trust --defaults --vcs-ref=HEAD "${copier_flags[@]+"${copier_flags[@]}"}" "${data_args[@]}" "$repo_root" "$dest"

if [ "$validation_scope" = test-workers ] || { [ "$profile" = web ] && [ "$validation_scope" = full ]; }; then
    if [ ! -x "$dest/scripts/e2e-run.sh" ]; then
        echo 'test-workers needs a Node profile (web, webapp, full, or meta)' >&2
        exit 2
    fi
    if have task && have node; then
        if run_quiet test-workers test_runner_workers; then
            echo 'Rendered test runner arguments and task tier checks passed'
        else
            fail=1
        fi
        if [ -n "${TEST_RUNNER_NODE_MODULES:-}" ]; then
            if [ ! -x "$TEST_RUNNER_NODE_MODULES/.bin/vitest" ] && [ ! -x "$TEST_RUNNER_NODE_MODULES/.bin/playwright" ]; then
                err 'TEST_RUNNER_NODE_MODULES needs an installed Vitest or Playwright executable'
            fi
            if [ -x "$TEST_RUNNER_NODE_MODULES/.bin/vitest" ]; then
                if run_quiet test-installed-vitest test_installed_vitest "$TEST_RUNNER_NODE_MODULES"; then
                    echo 'Installed Vitest worker ceiling and lifecycle checks passed'
                else
                    fail=1
                fi
            fi
            if [ -x "$TEST_RUNNER_NODE_MODULES/.bin/playwright" ]; then
                if run_quiet test-installed-playwright test_installed_playwright "$TEST_RUNNER_NODE_MODULES"; then
                    echo 'Installed Playwright worker ceiling and lifecycle checks passed'
                else
                    fail=1
                fi
            fi
        fi
    elif [ "$validation_scope" = test-workers ]; then
        echo 'test-workers requires task and node' >&2
        exit 1
    else
        have task || required task 'worker ceiling tests' || fail=1
        have node || required node 'worker ceiling tests' || fail=1
    fi
    if [ "$validation_scope" = test-workers ]; then exit "$fail"; fi
fi

if [ "$profile" = "full" ]; then
    invalid_id_dest="$job_tmp/render-invalid-integration-id"
    if copier copy --trust --defaults --vcs-ref=HEAD \
        "${copier_flags[@]+"${copier_flags[@]}"}" \
        "${data_args[@]}" --data ci_app_integration_id=not-a-number \
        "$repo_root" "$invalid_id_dest" >"$job_tmp/invalid-integration-id.log" 2>&1; then
        err "non-numeric ci_app_integration_id was accepted"
    elif ! grep -Fq 'CI APP INTEGRATION ID must be a positive integer' "$job_tmp/invalid-integration-id.log"; then
        err "invalid ci_app_integration_id failed without the expected validation message"
    fi
fi

# The full organization profile opts in; every other profile uses the default off.
# The ruleset matrix separately exercises default-off organization renders.
expected_queue=0
if [ "$profile" = full ]; then expected_queue=1; fi
if ! jq -e --argjson expected "$expected_queue" \
    '[.rules[] | select(.type == "merge_queue")] | length == $expected' \
    "$dest/.github/Branch Protection Ruleset - Protect Main.json" >/dev/null; then
    err "merge_queue rule count does not match availability for $profile"
fi

cd "$dest"

# --skip-tasks profiles have no `git init` task run; some validators
# (lefthook dump) need a git repo.
if [ ! -d .git ]; then
    git init -q
else
    # _tasks ran: git init must be followed by the initial scaffold commit —
    # gh repo create --push and task release:init both require HEAD to exist.
    git rev-parse HEAD >/dev/null 2>&1 || err "_tasks left the rendered repo without an initial commit"
fi

# ── 0a. Rendered repo passes its OWN file-hygiene gate ──────────────
# The generated project's `task lint:hygiene` (scripts/lint-hygiene.sh) is part
# of its merge gate. Running it here catches defects the other validators miss
# because they live in the SOURCE files, not the rendered structure — e.g. a
# `.jinja` whose whitespace-control strips the trailing newline (the LICENSE
# bug) or a shell script committed without its EOF newline. Needs only bash, git
# and `file` (which the job installs explicitly), so no `task install` is
# needed; runs against the freshly-rendered tree.
if [ -x scripts/lint-hygiene.sh ]; then
    ./scripts/lint-hygiene.sh || err "rendered output fails its own lint:hygiene gate"
fi

# ── 0a'. Rendered checksum pins keep their pairs ────────────────────
# The setup action's version and checksum pins sit inside jinja conditionals
# (yq only with use_skills_sync), so a gate that splits a pair — a hash left
# behind without its version line — is only visible after rendering. The guard
# reads tracked files, so it needs the scaffold commit; a --skip-tasks profile
# has none and is skipped.
if [ -x scripts/test-tool-pin-pairs.sh ] && git rev-parse --verify --quiet HEAD >/dev/null; then
    # No base in a fresh render: clear both inputs so harmon-init's own PR
    # context (GITHUB_BASE_REF) does not demand one.
    if pin_pairs_out="$(PIN_PAIRS_BASE='' GITHUB_BASE_REF='' ./scripts/test-tool-pin-pairs.sh 2>&1)"; then
        case "$pin_pairs_out" in
        *" pair(s) in "*) : ;;
        *) err "rendered setup action has no pin-pair markers: ${pin_pairs_out}" ;;
        esac
    else
        err "rendered output fails its own pin-pair guard: ${pin_pairs_out}"
    fi
fi

# ── 0b. Agent worktrees are ignored in BOTH layers ──────────────────
# A registered git worktree under .claude/worktrees/ is a gitlink with no
# `.gitmodules` entry. Left unignored it is swept into copier's dirty-tree wip
# commit (`git add -A`), and the nested clone then dies on a submodule it cannot
# resolve — the failure this ignore rule exists to prevent (#716). Nothing else
# gates the rule: the jinja dogfood check compares structure, not lines. Global
# excludes are switched off so a machine-level `.claude/` ignore cannot make a
# missing rule look present.
git -c core.excludesFile=/dev/null check-ignore -q .claude/worktrees/agent-x ||
    err "rendered .gitignore does not ignore .claude/worktrees/ (see #716)"
grep -qx '\.claude/worktrees/' "$repo_root/.gitignore" ||
    err "root .gitignore does not ignore .claude/worktrees/ (see #716)"

# ── 0. AGENTS.md is canonical; CLAUDE.md/GEMINI.md + copilot-instructions.md
#       symlink to it (copilot's canonical file lives under .github/). ──
if [ ! -f AGENTS.md ]; then
    err "AGENTS.md missing from rendered output"
fi
for link in CLAUDE.md GEMINI.md; do
    if [ ! -L "$link" ] || [ "$(readlink "$link")" != "AGENTS.md" ]; then
        err "$link should be a symlink to AGENTS.md"
    fi
done
if [ ! -L .github/copilot-instructions.md ] ||
    [ "$(readlink .github/copilot-instructions.md)" != "../AGENTS.md" ]; then
    err ".github/copilot-instructions.md should be a symlink to ../AGENTS.md"
fi
# The visible stage ledger (#965): AGENTS.md's "Stage Ledger" section must ship
# the canonical Stage/Round/Next table, its full glyph legend, and the
# maintainer-override rule in every profile — and the root dogfood copy must
# carry the same, since this test otherwise inspects only the rendered file (see
# "Dogfood parity"). The integrate glyph was `shepherd` until #1082 retired that
# name; the legend tracks the stage names AGENTS.md actually uses.
assert_stage_ledger() {
    local file="$1" label="$2" taskfile="$3" block flat glyph
    grep -qF 'Post a visible stage ledger' "$file" ||
        err "$label lost the stage-ledger policy (#965)"
    # The canonical table must be one contiguous block: header, rule, then the
    # Stage / Round / Next rows in that order, the Stage row carrying round n/cap.
    block="$(grep -A4 -F '| 📍 Ledger | |' "$file" || true)"
    [ "$(printf '%s\n' "$block" | wc -l | tr -d ' ')" = "5" ] ||
        err "$label stage-ledger table is not a contiguous 5-line block (#965)"
    grep -qx '|---|---|' < <(sed -n 2p <<<"$block") ||
        err "$label stage-ledger table lacks its header rule (#965)"
    grep -qE '^\| \*\*Stage\*\* \| .*round [0-9]+/[0-9]+' < <(sed -n 3p <<<"$block") ||
        err "$label stage-ledger Stage row does not show round n/cap (#965)"
    grep -qF '| **Round** |' < <(sed -n 4p <<<"$block") ||
        err "$label stage-ledger Round row is missing or out of order (#965)"
    grep -qF '| **Next** |' < <(sed -n 5p <<<"$block") ||
        err "$label stage-ledger Next row is missing or out of order (#965)"
    # Profile coherence: a copy without the second-model reviewer must not tell
    # the agent to run a task its Taskfile does not define.
    if ! grep -qE '^  challenge:' "$taskfile"; then
        ! grep -qF 'task challenge' <<<"$block" ||
            err "$label stage-ledger example cites task challenge in a profile without it (#965)"
    fi
    # Prose wraps, so flatten before matching the multi-word phrases.
    flat="$(tr '\n' ' ' <"$file")"
    grep -qF 'round n/cap' <<<"$flat" ||
        err "$label stage ledger does not show the round against its cap (#965)"
    grep -qF 'silently returning to the default sequence is forbidden' <<<"$flat" ||
        err "$label stage ledger lost the maintainer-override rule (#965)"
    grep -qF 'counted and capped separately and never combined' <<<"$flat" ||
        err "$label stage ledger lost the independent-caps rule (#965)"
    grep -qF 'not as a disposition' <<<"$flat" ||
        err "$label stage ledger lets an override settle an open P0/P1 (#965)"
    # The complete legend: every glyph keeps its one meaning.
    for glyph in '🔨 implement' '🧪 verify' '⚔️ challenge' '🔍 review' '🏗️ ci' \
        '🛡️ security' '🧩 integrate' '✅ clean/green' '🔴 P0/P1 open' \
        '🟡 P2 deferred' '⚪ P3 noted' '⏳ waiting on CI or a reviewer' \
        '⛔ blocked/escalating' '🏁 stage converged' '👤 needs the operator' \
        '❓ question waiting on the operator' '🚀 merge-ready' '📦 parked' \
        '📝 draft PR' '💤 quiet past the stall threshold' '⏰ past deadline' \
        '🔁 behind base' '🔧 fix round in progress' \
        '💬 review thread awaiting a reply' \
        '🧊 held by a limit (gate concurrency, capacity)' \
        '♻️ review verdict carried to a new head' '🪫 usage limit reached' \
        '🔋 where 🪫 does not render' '🎉 merged' \
        '🟩 🟨 🟥 are reserved for file overlap'; do
        grep -qF "$glyph" <<<"$flat" ||
            err "$label stage-ledger legend is missing '$glyph' (#965)"
    done
    # The retired integrate glyph must not survive anywhere in this file (#2284).
    if grep -qF '🚢' "$file"; then
        err "$label still uses the retired 🚢 integrate glyph (#2284)"
    fi
}
assert_stage_ledger AGENTS.md "rendered AGENTS.md" Taskfile.yml
assert_stage_ledger "$repo_root/AGENTS.md" "root AGENTS.md" "$repo_root/Taskfile.yml"
[ -x scripts/check-agent-instructions-size.sh ] ||
    err "AGENTS.md size advisory is missing or not executable"
[ -x scripts/test-agent-instructions-size.sh ] ||
    err "AGENTS.md size advisory tests are missing or not executable"
grep -q 'audit:agent-instructions:' Taskfile.yml ||
    err "Taskfile does not expose the AGENTS.md size advisory"
grep -q 'test:agent-instructions-size:' Taskfile.yml ||
    err "Taskfile does not test the AGENTS.md size advisory"
./scripts/test-agent-instructions-size.sh >/dev/null ||
    err "AGENTS.md size advisory regression tests failed"

# ── 1. Generated Taskfile parses ────────────────────────────────────
if [ -f Taskfile.yml ]; then
    if have task; then
        task --list-all >/dev/null || err "generated Taskfile.yml does not parse (task --list-all)"
    else
        required task "Taskfile parse check" || fail=1
    fi
else
    err "no Taskfile.yml generated"
fi

# ── 1-ci. verify <-> required CI parity holds in every render profile (#1461) ──
# Both run their `test:*` targets through the one aggregate task, so a rendered
# repo's required Build workflow runs every target its `verify` runs. Asserted
# three ways: the `repo-guards` job calls the CI aggregate, `verify` lists it itself, and
# every `test:*` target in verify's plan is in the aggregate's plan — then the
# rendered guard (with its planted cases) runs. The first two are plain text
# checks on the rendered files (a block runs from its two-space-indented key to
# the next one), the third asks `task` for the plan.
if [ -f .github/workflows/build.yml ]; then
    awk '/^  repo-guards:[[:space:]]*$/ { on = 1; next } on && /^  [^ #]/ { exit } on' .github/workflows/build.yml |
        grep -E '^[[:space:]]*(-[[:space:]]+)?run:[[:space:]]+task ci:repo-guards[[:space:]]*$' >/dev/null ||
        err "rendered build.yml's repo-guards job does not call \`task ci:repo-guards\` in a step"
    awk '/^  verify:[[:space:]]*$/ { on = 1; next } on && /^  [^ #]/ { exit } on' Taskfile.yml |
        grep -E '^[[:space:]]+-[[:space:]]+task:[[:space:]]+test:suite[[:space:]]*$' >/dev/null ||
        err "rendered \`verify\` does not list \`task: test:suite\` itself"
    if have task; then
        # A plan that cannot be read (a broken rendered Taskfile) must fail the
        # profile, not leave the loop below with no targets to compare.
        parity_plans_ok=1
        parity_verify_plan="$(task --color=false --dry verify 2>&1)" || {
            echo "$parity_verify_plan" >&2
            err "could not read the plan of rendered \`task verify\` (task --dry verify failed), so verify <-> CI parity was not compared"
            parity_plans_ok=0
        }
        parity_suite_plan="$(task --color=false --dry test:suite 2>&1)" || {
            echo "$parity_suite_plan" >&2
            err "could not read the plan of rendered \`task test:suite\` (task --dry test:suite failed), so verify <-> CI parity was not compared"
            parity_plans_ok=0
        }
        if [ "$parity_plans_ok" = 1 ]; then
            for parity_target in $(grep -oE '^task: \[test:[^]]+\]' <<<"$parity_verify_plan" | sed -E 's/^task: \[(.*)\]$/\1/'); do
                grep -qF "task: [${parity_target}]" <<<"$parity_suite_plan" ||
                    err "rendered verify runs ${parity_target}, which the required Build workflow's test:suite does not"
            done
        fi
        run_quiet verify-ci-parity ./scripts/test-verify-ci-parity.sh ||
            err "rendered test-verify-ci-parity.sh fails"
    else
        required task "verify <-> CI parity" || fail=1
    fi
fi

# ── 1a. Machine-readable agent vocabulary survives every render profile ──
if [ ! -x scripts/test-agent-registry.sh ]; then
    err "agent registry test is missing or not executable"
elif ! ./scripts/test-agent-registry.sh; then
    err "rendered agent registry fails its schema/semantic contract"
fi
if have task; then
    grep -qF './scripts/test-agent-registry.sh' \
        <<<"$(task --color=false --dry verify 2>&1 || true)" ||
        err "task verify does not reach test:agent-registry"
else
    required task "agent registry verify reachability" || fail=1
fi
if [ -f .github/workflows/build.yml ]; then
    suite_runs test:agent-registry ||
        err "required CI does not run test:agent-registry"
fi
case "$profile" in
full)
    jq -e '.trusted_orchestrator_actor_ids == [37220977, 269859446]' agent-registry.json >/dev/null ||
        err "agent-registry.json did not render expected trusted_orchestrator_actor_ids in full profile"
    ;;
minimal)
    jq -e '.trusted_orchestrator_actor_ids == null' agent-registry.json >/dev/null ||
        err "agent-registry.json rendered unexpected trusted_orchestrator_actor_ids in minimal profile"
    ;;
esac

# The offline registry-drift gate binds label provisioning, provider wrappers,
# and Foreman adapter selectors to the registry. It ships unconditionally and
# must pass on EVERY profile — including ones with no setup-github-labels.sh or
# claude-providers.sh, which it skips loudly rather than failing on.
if [ ! -x scripts/test-registry-drift.sh ]; then
    err "registry-drift gate is missing or not executable"
elif ! ./scripts/test-registry-drift.sh; then
    err "rendered registry drifts from agent-registry.json (labels/wrappers/adapters)"
fi
if have task; then
    grep -qF './scripts/test-registry-drift.sh' \
        <<<"$(task --color=false --dry verify 2>&1 || true)" ||
        err "task verify does not reach test:registry-drift"
else
    required task "registry-drift verify reachability" || fail=1
fi
if [ -f .github/workflows/build.yml ]; then
    suite_runs test:registry-drift ||
        err "required CI does not run test:registry-drift"
fi

# The published family/harness tables are generated from the registry and gated
# against it (ADR 2026-08-07 D10). Like the drift gate it ships unconditionally and
# passes on every profile — it says so and skips where the profile's
# project_management answer renders no GitHub Projects document. Called bare
# here, so the answers-file DEFAULT path is exercised too.
if [ ! -x scripts/test-registry-docs.sh ]; then
    err "registry documentation gate is missing or not executable"
elif ! ./scripts/test-registry-docs.sh; then
    err "rendered registry documentation drifts from agent-registry.json"
fi
# ...and the generated task must supply the CONFIGURED answers-file name, not
# rely on that default: a repo copied with `--answers-file custom.yml` has no
# `.copier-answers.yml`, and the check would then misread which document was
# rendered at docs/project-management.md. It travels as an ENV value so an
# apostrophe in the name cannot break out of a shell argument, and `tojson`
# keeps it a valid YAML scalar — assert the rendered value round-trips to the
# answers file that actually exists.
grep -qE '^ *COPIER_ANSWERS_FILE: ' Taskfile.yml ||
    err "test:registry-docs does not supply the configured Copier answers-file name"
rendered_answers="$(sed -n 's/^ *COPIER_ANSWERS_FILE: //p' Taskfile.yml | sed -n '1p' | tr -d '"')"
[ -f "$rendered_answers" ] ||
    err "test:registry-docs names a Copier answers file that does not exist: '${rendered_answers}'"
if have task; then
    verify_dry="$(task --color=false --dry verify 2>&1 || true)"
    grep -qF './scripts/test-registry-docs.sh' <<<"$verify_dry" ||
        err "task verify does not reach test:registry-docs"
    # End-to-end: run the task itself, so the env plumbing is exercised rather
    # than just asserted.
    run_quiet registry-docs task --color=false test:registry-docs ||
        err "task test:registry-docs fails in the rendered repo"
else
    required task "registry-docs verify reachability" || fail=1
fi
if [ -f .github/workflows/build.yml ]; then
    suite_runs test:registry-docs ||
        err "required CI does not run test:registry-docs"
fi

# ── 1a-bis. The worktree entrypoint is wired in the rendered repo ───
# The scripts are byte-identical root<->template twins (dogfood parity gates
# that), so what needs proving HERE is the rendered wiring: the tasks exist,
# `verify` reaches the behavioral test, and CI runs it. The test itself is
# executed end-to-end too, because the fixture it builds is hermetic.
for wt_script in scripts/worktree-new.sh scripts/worktree-rm.sh scripts/test-worktree.sh; do
    [ -x "$wt_script" ] || err "worktree entrypoint script missing or not executable: ${wt_script}"
done
grep -q '^  worktree:new:' Taskfile.yml || err "generated Taskfile is missing worktree:new"
grep -q '^  worktree:rm:' Taskfile.yml || err "generated Taskfile is missing worktree:rm"
if have task; then
    verify_dry="$(task --color=false --dry verify 2>&1 || true)"
    grep -qF './scripts/test-worktree.sh' <<<"$verify_dry" ||
        err "task verify does not reach test:worktree"
    run_quiet worktree task --color=false test:worktree ||
        err "task test:worktree fails in the rendered repo"

    # ...and the issue's own acceptance path, against THIS rendered repo rather
    # than the test's hermetic fixture: create a real worktree and run a real
    # task inside it. The fixture proves the scripts' logic; only this proves
    # the GENERATED Taskfile and its includes resolve from a linked worktree,
    # where `.git` is a file and the working directory is not the repo root.
    # --no-install keeps it offline; lint:hygiene is the gate that needs only
    # bash, git and `file`, which this job already has.
    if ./scripts/worktree-new.sh smoke --no-install >"$job_tmp/smoke-new.log" 2>&1; then
        run_quiet --in .worktrees/smoke smoke-check task --color=false --dry check ||
            err "task check does not resolve inside a worktree of the rendered repo"
        run_quiet --in .worktrees/smoke smoke-hygiene task --color=false lint:hygiene ||
            err "task lint:hygiene fails inside a worktree of the rendered repo"
        run_quiet smoke-rm ./scripts/worktree-rm.sh smoke ||
            err "worktree:rm failed to remove the smoke worktree in the rendered repo"
        [ -e .worktrees/smoke ] && err "worktree:rm left the smoke worktree behind"
    else
        # A render whose _tasks were skipped has no commit for the worktree to
        # check out; that is a property of the profile, not a failure — so the
        # capture above is replayed only where HEAD exists and the failure is
        # therefore real. run_quiet cannot be used here: it replays on every
        # nonzero exit, which would make the legitimate no-commit path noisy.
        if git rev-parse HEAD >/dev/null 2>&1; then
            dump_log smoke-new
            err "worktree:new failed in the rendered repo"
        fi
    fi
else
    required task "worktree entrypoint reachability" || fail=1
fi
if [ -f .github/workflows/build.yml ]; then
    suite_runs test:worktree ||
        err "required CI does not run test:worktree"
fi

# ── 1a-ter. Every profile RUNS its docs-presence gate, not just proves
#            it's wired ──────────────────────────────────────────────
# harmon-init#883 AC-2: the reachability checks above only prove a target is
# reachable from `task verify` via a `--dry` grep — never that it PASSES.
# That gap is exactly how #873 shipped: test:label-registry's docs-presence
# check misfired on every linear-profile render (it assumed
# docs/project-management.md always carries the GitHub taxonomy markers,
# which the Linear variant never renders), and the render matrix plus five
# local CI mirrors stayed green because nothing here ever EXECUTED the gate
# against a rendered repo — only cloud review caught it.
#
# Reachability and execution catch different regressions, so keep both: the
# `--dry` grep proves `verify` calls the target, the run proves the target
# passes. There was no reachability grep for test:label-registry either, so
# this adds one.
#
# Unconditional, like every sibling check in this section:
# scripts/test-label-registry.sh and the `test:label-registry` task render in
# every profile with no copier conditional, so there is nothing to gate on.
# The `meta` profile is what makes this catch #873 specifically — it is the
# only one rendering project_management=linear — but a github-variant
# regression is worth catching just as much, and running everywhere is cheap
# (measured under 1s: `time` on the dry-run grep plus the execution, against
# a real --skip-tasks render).
#
# Deliberately NOT the whole of `task verify`. Measured directly (`time task
# --color=false verify`) against a real --skip-tasks meta render: 2:45
# (165.73s) wall-clock, offline, with no `task install` run. Every other
# target in a full `verify` (lint:*, test:hooks, test:statusline,
# test:session-cleanup, test:codex-review, etc.) is profile-INDEPENDENT — it
# would pass or fail identically whatever project_management renders — so
# running it here would quietly make this script the template's only
# end-to-end regression suite for code unrelated to #883, roughly doubling
# each profile's runtime for coverage the issue never asked for.
# test:label-registry is the opposite: its PASS/FAIL depends on the rendered
# project-management variant, and it needs only node+jq+python3 against
# already-rendered JSON/Markdown (no `task install`, no git history beyond
# `git init`, no network).
if have task; then
    verify_dry="$(task --color=false --dry verify 2>&1 || true)"
    grep -qF './scripts/test-label-registry.sh' <<<"$verify_dry" ||
        err "task verify does not reach test:label-registry"
    run_quiet label-registry task --color=false test:label-registry ||
        err "task test:label-registry fails in the rendered repo (the #873/#883 class of regression: a docs-presence check misfiring on the rendered project_management variant)"
else
    required task "label-registry verify reachability + execution" || fail=1
fi
if [ -f .github/workflows/build.yml ]; then
    suite_runs test:label-registry ||
        err "required CI does not run test:label-registry"
fi

# ── 1b. Free security policy renders as a coherent stack ───────────
[ -x scripts/run-semgrep.sh ] || err "pinned Semgrep CE runner missing or not executable"
grep -q 'brew "uv"' Brewfile || err "Brewfile must install uv for the Semgrep runner"
! grep -qi 'snyk' Brewfile || err "Brewfile must not install optional Snyk"
[ -x scripts/install-brewfile.sh ] || err "Brewfile install helper missing or not executable"
grep -q -- '- ./scripts/install-brewfile.sh' Taskfile.yml ||
    err "install must delegate to the fail-closed Brewfile helper"
if sed -n '/^  install:/,/^  install:hooks:/p' Taskfile.yml | grep 'brew bundle' >/dev/null; then
    err "install must not inline brew bundle"
fi
if grep -q 'brew "pnpm"' Brewfile; then
    grep -q -- '- ./scripts/bootstrap-pnpm.sh' \
        < <(sed -n '/^  install:/,/^  install:hooks:/p' Taskfile.yml) ||
        err "Node install must invoke pnpm ownership migration"
    [ -x scripts/bootstrap-pnpm.sh ] ||
        err "Node bootstrap pnpm migration helper is missing or not executable"
    grep -q 'command -v brew' scripts/bootstrap-pnpm.sh ||
        err "Node bootstrap must guard Homebrew availability"
    grep -q 'HARMON_TOOLCHAIN_MANIFEST' scripts/bootstrap-pnpm.sh ||
        err "Node bootstrap must recognise the harmon toolchain manifest"
    grep -q 'brew install node' scripts/bootstrap-pnpm.sh ||
        err "Node bootstrap must install npm before migrating pnpm ownership"
    grep -q 'HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1' scripts/bootstrap-pnpm.sh ||
        err "Node bootstrap must suppress cascading dependent upgrades"
    grep -q 'brew install pnpm' scripts/bootstrap-pnpm.sh ||
        err "Node bootstrap must install pnpm with Homebrew"
    grep -q 'npm uninstall --global --prefix "$brew_prefix" pnpm' scripts/bootstrap-pnpm.sh ||
        err "Node bootstrap must retire only Homebrew-prefix npm ownership"
    grep -q 'brew unlink pnpm' scripts/bootstrap-pnpm.sh ||
        err "Node bootstrap must clear stale Homebrew link metadata"
    grep -q 'brew link --overwrite pnpm' scripts/bootstrap-pnpm.sh ||
        err "Node bootstrap must link the pnpm formula"
    ! grep -q -- '- npm install -g pnpm' Taskfile.yml ||
        err "Node bootstrap must not install pnpm globally with npm"
    if have task; then
        HARMON_TEST_PNPM_BOOTSTRAP_ONLY=1 task test:tasks ||
            err "rendered Node pnpm bootstrap tests failed"
    else
        required task "rendered Node task tests" || fail=1
    fi
fi
grep -q '^  security:sast:snyk:' Taskfile.yml || err "explicit optional Snyk SAST target missing"
grep -q '^  security:sca:snyk:' Taskfile.yml || err "explicit optional Snyk SCA target missing"
grep -q 'snyk test --all-projects' Taskfile.yml || err "Snyk SCA must scan every detected manifest"
grep -q '^  snyk:' .github/actions/setup/action.yml || err "shared setup action is missing the opt-in Snyk installer"
grep -q 'SNYK_VERSION=' .github/actions/setup/action.yml || err "Snyk CLI must be pinned and Renovate-manageable"
python3 - <<'PY' || err "rendered workflows/actions violate the job-private pnpm store contract"
import pathlib
import re
import sys

roots = (
    pathlib.Path(".github/actions"),
    pathlib.Path(".github/workflows"),
    pathlib.Path("scripts"),
)


def is_contract_file(path: pathlib.Path) -> bool:
    return path.suffix in {".yml", ".yaml"} or (
        path.suffix == ".sh" and path.parts[:1] == ("scripts",)
    )


files = [
    path
    for root in roots
    if root.is_dir()
    for path in root.rglob("*")
    if path.is_file() and is_contract_file(path)
]
violations = []


SETUP_ACTION_PATH = pathlib.Path(".github/actions/setup/action.yml")


def contract_violations(source: str, path: "pathlib.Path | None" = None) -> list[str]:
    flat = re.sub(r"\\\s*\n", " ", source).replace("\n", " ")
    problems = []
    package_config_set = r"\b(?:pnpm|npm|yarn)\b(?=[^;&]{0,240}\bconfig\b)(?=[^;&]{0,240}\bset\b)[^;&]{0,240}"
    if re.search(package_config_set, flat):
        problems.append("workflows must use job-scoped environment variables, not package-manager config set")
    if re.search(r"(?:>>?|\btee\b(?:\s+-a)?)\s*[\"']?(?:~|\$\{?HOME\}?)/\.npmrc", flat):
        problems.append("workflows must not write the user-global .npmrc")
    if re.search(r"(?:>>?|\btee\b(?:\s+-a)?)\s*[\"']?(?:~|\$\{?HOME\}?)/\.config/(?:pnpm|npm|yarn)\b", flat):
        problems.append("workflows must not write user-global package-manager configuration")
    if re.search(
        r"\bpnpm\b[^;&]{0,240}(?:--store-dir(?:=|\s+)|--store\s+|--config[.-]store-dir(?:=|\s+))",
        flat,
    ):
        problems.append("workflows must not override pnpm's job-private store on a command")
    # Each literal store export line (PNPM_CONFIG_STORE_DIR/npm_config_store_dir) is
    # only exempt from the inline-override check in the one file that owns it, and
    # only when the store_dir assignment that reaches it — the nearest one above,
    # not merely any assignment anywhere in the file — derives from $RUNNER_TEMP.
    # A file-wide search would stay satisfied by an unrelated later assignment
    # (e.g. the verification step's own store_dir) even if the export step's own
    # assignment were changed to a persistent path.
    path_is_setup_action = path == SETUP_ACTION_PATH
    # Only the recovery helper may switch to its freshly-created RUNNER_TEMP
    # directory. The fixture's initial values are private to its own temp tree.
    recovery_export = re.compile(r'^\s*export (?:PNPM_CONFIG_STORE_DIR|npm_config_store_dir)="\$fresh"\s*$')
    fixture_export = 'export PNPM_CONFIG_STORE_DIR="$RUNNER_TEMP/.pnpm-store" npm_config_store_dir="$RUNNER_TEMP/.pnpm-store"'
    recovery_safe = False
    reaching_store_dir_is_runner_temp = False
    for line in source.splitlines():
        if re.match(r"^\s*fresh=", line):
            recovery_safe = path == pathlib.Path("scripts/pnpm-install.sh") and line.strip() == (
                'fresh="$(mktemp -d "${RUNNER_TEMP}/pnpm-recovery.XXXXXX")" || {'
            )
        if re.match(r"^\s*store_dir=", line):
            reaching_store_dir_is_runner_temp = bool(
                re.search(r"store_dir=\"?\$\{?RUNNER_TEMP\}?/", line)
            )
        if (recovery_safe and recovery_export.fullmatch(line)) or (
            path == pathlib.Path("scripts/test-pnpm-install.sh") and line.strip() == fixture_export
        ):
            continue
        if re.search(
            r"^\s*(?:export\s+)?[\"']?(?:PNPM_CONFIG_STORE_DIR|npm_config_store_dir)[\"']?\s*[:=]",
            line,
            flags=re.IGNORECASE,
        ):
            problems.append("workflows must export the pnpm store only through the shared setup action")
        elif re.search(r"\b(?:PNPM_CONFIG_STORE_DIR|npm_config_store_dir)\s*=", line, flags=re.IGNORECASE) and not (
            path_is_setup_action
            and reaching_store_dir_is_runner_temp
            and re.search(
                r'^\s*echo\s+["\'](?:PNPM_CONFIG_STORE_DIR|npm_config_store_dir)=\$\{store_dir\}["\']\s*>>\s*["\']\$GITHUB_ENV["\']\s*$',
                line,
            )
        ):
            problems.append("workflows must not override the pnpm store inline")
    if re.search(r"\$\{?GITHUB_WORKSPACE\}?/\.\.", flat):
        problems.append("store paths must not escape GITHUB_WORKSPACE")
    return problems


# Negative controls prove this guard fails on both regression classes rather
# than merely scanning the current render and reporting it clean.
if not is_contract_file(pathlib.Path("scripts/pnpm-store-negative-control.sh")):
    print("pnpm-store guard does not scan rendered scripts/*.sh", file=sys.stderr)
    raise SystemExit(1)

for fixture in (
    'run: pnpm config set store-dir "$RUNNER_TEMP/store" --global',
    'run: pnpm -g config set "store-dir" "$RUNNER_TEMP/store"',
    'run: pnpm config --global set "store-dir" "$RUNNER_TEMP/store"',
    'run: pnpm config set --location=global "store-dir" "$RUNNER_TEMP/store"',
    'run: pnpm config set "store-dir" "$RUNNER_TEMP/store"',
    'run: npm config set "store-dir" "$RUNNER_TEMP/store" --global',
    'run: yarn config set cache-folder "$HOME/.cache/yarn"',
    'run: echo "store-dir=$RUNNER_TEMP/store" >> ~/.npmrc',
    'run: echo "store-dir=$RUNNER_TEMP/store" | tee -a "$HOME/.npmrc"',
    'run: echo "store-dir=$RUNNER_TEMP/store" >> ~/.config/pnpm/rc',
    'run: pnpm install --store-dir "$HOME/.pnpm-store"',
    'run: pnpm --config.store-dir="$HOME/.pnpm-store" install',
    'run: PNPM_CONFIG_STORE_DIR="$HOME/.pnpm-store" pnpm install',
    'run: pnpm_config_store_dir="$HOME/.pnpm-store" pnpm install',
    'run: npm_config_store_dir="$HOME/.pnpm-store" pnpm install',
    'env:\n  npm_config_store_dir: "$HOME/.pnpm-store"',
    'env:\n  "NPM_CONFIG_STORE_DIR": "$HOME/.pnpm-store"',
    'run: echo "npm_config_store_dir=${GITHUB_WORKSPACE}/../.pnpm-store"',
    'env:\n  PNPM_CONFIG_STORE_DIR: "$HOME/.pnpm-store"',
    'env:\n  "PNPM_CONFIG_STORE_DIR": "$HOME/.pnpm-store"',
    'run: echo "PNPM_CONFIG_STORE_DIR=${GITHUB_WORKSPACE}/../.pnpm-store"',
):
    if not contract_violations(fixture):
        print(f"pnpm-store guard missed its negative control: {fixture}", file=sys.stderr)
        raise SystemExit(1)

# Recovery exports are valid only in the helper and only with its fixed
# RUNNER_TEMP mktemp pattern; persistent and other-script overrides still fail.
recovery_line = 'export PNPM_CONFIG_STORE_DIR="$fresh"'
private_recovery = 'fresh="$(mktemp -d "${RUNNER_TEMP}/pnpm-recovery.XXXXXX")" || {'
for source, path in (
    (f'fresh="$HOME/store"\n{recovery_line}', pathlib.Path("scripts/pnpm-install.sh")),
    (f'{private_recovery}\n{recovery_line}', pathlib.Path("scripts/other.sh")),
    (f'{private_recovery}\nfresh="$HOME/store"\n{recovery_line}', pathlib.Path("scripts/pnpm-install.sh")),
    (f'fresh="$HOME/store"\n{recovery_line}\n{private_recovery}', pathlib.Path("scripts/pnpm-install.sh")),
):
    if not contract_violations(source, path):
        print("pnpm-store guard missed a recovery override negative control", file=sys.stderr)
        raise SystemExit(1)

# The literal safe-echo line is exempt only in the shared setup action, and only
# when that file derives store_dir from $RUNNER_TEMP — matching the echo text
# alone can't distinguish a job-private export from a persistent one.
RUNNER_TEMP_ASSIGNMENT = 'store_dir="${RUNNER_TEMP}/.pnpm-store"'
HOME_ASSIGNMENT = 'store_dir="$HOME/.pnpm-store"'

for key in ("PNPM_CONFIG_STORE_DIR", "npm_config_store_dir"):
    SAFE_EXPORT_LINE = f'echo "{key}=${{store_dir}}" >> "$GITHUB_ENV"'
    if contract_violations(f"{RUNNER_TEMP_ASSIGNMENT}\n{SAFE_EXPORT_LINE}", SETUP_ACTION_PATH):
        print("pnpm-store guard flagged its own job-private export as a violation", file=sys.stderr)
        raise SystemExit(1)

    for fixture_source, fixture_path, label in (
        (f"{RUNNER_TEMP_ASSIGNMENT}\n{SAFE_EXPORT_LINE}", None, "outside the shared setup action"),
        (f"{HOME_ASSIGNMENT}\n{SAFE_EXPORT_LINE}", SETUP_ACTION_PATH, "store_dir not derived from $RUNNER_TEMP"),
        (
            f"{HOME_ASSIGNMENT}\n{SAFE_EXPORT_LINE}\n{RUNNER_TEMP_ASSIGNMENT}",
            SETUP_ACTION_PATH,
            "a later unrelated $RUNNER_TEMP assignment must not retroactively excuse an earlier persistent one",
        ),
    ):
        if not contract_violations(fixture_source, fixture_path):
            print(f"pnpm-store guard missed its negative control: {label}", file=sys.stderr)
            raise SystemExit(1)

for path in files:
    text = path.read_text()
    violations.extend(f"{path}: {problem}" for problem in contract_violations(text, path))

if violations:
    print("\n".join(violations), file=sys.stderr)
    raise SystemExit(1)
PY
if [ -f prettier.config.cjs ] || [ -f pyproject.toml ]; then
    grep -q '^  install-deps:' .github/actions/setup/action.yml ||
        err "dependency-bearing profiles must expose the install-deps input"
else
    ! grep -q '^  install-deps:' .github/actions/setup/action.yml ||
        err "dependency-free profiles must not expose an unused install-deps input"
fi
[ -x scripts/install-brewfile.sh ] || err "Brewfile install helper missing or not executable"
grep -q -- '- ./scripts/install-brewfile.sh' Taskfile.yml ||
    err "install must delegate to the fail-closed Brewfile helper"
if sed -n '/^  install:/,/^  install:hooks:/p' Taskfile.yml | grep 'brew bundle' >/dev/null; then
    err "install must not inline brew bundle"
fi
if grep -q 'brew "pnpm"' Brewfile; then
    grep -q 'PNPM_CONFIG_STORE_DIR=${store_dir}' .github/actions/setup/action.yml ||
        err "shared setup action does not export the job-private pnpm store"
    grep -q 'npm_config_store_dir=${store_dir}' .github/actions/setup/action.yml ||
        err "shared setup action does not export the pnpm 10 job-private store"
    grep -q 'resolved="$(pnpm config get store-dir)"' .github/actions/setup/action.yml ||
        err "shared setup action does not verify pnpm's configured store base"
    grep -q 'effective="$(pnpm store path)"' .github/actions/setup/action.yml ||
        err "shared setup action does not print pnpm's effective store path"
    export_line=$(grep -n 'name: Export job-private pnpm store' .github/actions/setup/action.yml | cut -d: -f1)
    node_line=$(grep -n 'uses: actions/setup-node@' .github/actions/setup/action.yml | cut -d: -f1)
    verify_line=$(grep -n 'name: Verify job-private pnpm store' .github/actions/setup/action.yml | cut -d: -f1)
    [ "$export_line" -lt "$node_line" ] && [ "$node_line" -lt "$verify_line" ] ||
        err "pnpm store export must precede setup-node and verification must follow it"
fi
if [ -f .github/workflows/deploy-preview.yml ]; then
    grep -q 'uses: ./.github/actions/setup' .github/workflows/deploy-preview.yml ||
        err "deploy-preview must use the shared job-private pnpm setup"
    grep -q 'uses: ./.github/actions/setup' .github/workflows/release.yml ||
        err "production deploy must use the shared job-private pnpm setup"
    grep -A4 'uses: ./.github/actions/setup' .github/workflows/release.yml | grep 'cache: "false"' >/dev/null ||
        err "production deploy must disable the lower-trust pnpm Actions cache"
fi
if [ -f pyproject.toml ]; then
    grep -q 'if \[ -f uv.lock \]; then' .github/actions/setup/action.yml ||
        err "Python setup must detect a committed uv.lock"
    grep -q 'uv sync --locked' .github/actions/setup/action.yml ||
        err "Python setup must enforce the committed uv.lock"
fi
grep -q 'task security:sast' .github/workflows/build.yml || err "build workflow is missing the Semgrep SAST route"
jq -e '.vulnerabilityAlerts.enabled == true' renovate.json >/dev/null ||
    err "Renovate vulnerability-alert remediation must be enabled"
# Asserted separately from the field above because the two feeds have different
# reach and neither substitutes for the other: the Dependabot feed carries
# transitive advisories, OSV covers direct dependencies without depending on
# GitHub Advanced Security. Its schema default is false, so a dropped field
# silently disables the feed — and the jinja structure gate compares headings
# and tasks, not JSON fields, so nothing else here would notice.
jq -e '.osvVulnerabilityAlerts == true' renovate.json >/dev/null ||
    err "Renovate OSV vulnerability alerts must be enabled"
# Rendered repos protect the default branch with a ruleset, not classic branch
# protection, so Renovate's default rebaseWhen=auto rebases a behind PR only
# on conflict (#2012). The catch-up rule for bot PRs in AGENTS.md depends on
# this, so both travel together, and the root dogfood copy says the same.
jq -e '.rebaseWhen == "behind-base-branch"' renovate.json >/dev/null ||
    err "Renovate must rebase PRs that fall behind the base branch (rebaseWhen)"
for agents_file in AGENTS.md "$repo_root/AGENTS.md"; do
    grep -Fq 'Catch a Renovate PR up with its rebase checkbox, never update-branch.' "$agents_file" ||
        err "$agents_file is missing the Renovate PR catch-up rule"
    grep -Fq 'only when every non-bot commit is a clean catch-up merge' "$agents_file" ||
        err "$agents_file is missing the modified bot-branch recovery rule"
    grep -Fq 'PR through its rebase checkbox, never update-branch.' "$agents_file" ||
        err "$agents_file handoff check does not scope update-branch away from Renovate PRs"
done
# Check every rendered profile, including profiles without a given ecosystem:
# later package-specific rules must not take a lockfile update out of its group.
python3 - renovate.json <<'PYGROUP' || err "rendered Renovate lockfile grouping is incomplete"
import json
import sys

with open(sys.argv[1], encoding="utf-8") as config_file:
    config = json.load(config_file)
rules = config["packageRules"]
for manager, expected in (("npm", "npm dependencies"), ("pep621", "Python dependencies"),
                          ("gomod", "Go dependencies"), ("terraform", "Terraform providers")):
    matching = [rule for rule in rules if rule.get("matchManagers") == [manager]
                and rule.get("groupName") == expected
                and set(rule.get("matchUpdateTypes", [])) == {"minor", "patch", "pin", "digest"}]
    if len(matching) != 1:
        sys.exit(f"{manager}: expected one non-major group")
    major = [rule for rule in rules if manager in rule.get("matchManagers", [])
             and rule.get("matchUpdateTypes") == ["major"] and "groupName" in rule]
    if not major or major[-1]["groupName"] is not None or rules.index(major[-1]) < rules.index(matching[0]):
        sys.exit(f"{manager}: majors are not isolated after the group")
# Evaluate representative extracted dependencies against all later rules, not
# just the presence of the four group declarations. This is a finite glob
# subset for these fixtures; unknown matcher keys fail rather than being ignored.
import fnmatch
supported = {"matchManagers", "matchUpdateTypes", "matchDepTypes", "matchDatasources", "matchFileNames", "matchPackageNames", "matchDepNames"}
for rule in rules:
    unknown = {key for key in rule if key.startswith("match")} - supported
    if unknown:
        sys.exit(f"unsupported finite policy matcher(s): {sorted(unknown)}")
    if any("**/" in pattern for pattern in rule.get("matchFileNames", [])):
        sys.exit(f"unsupported globstar-directory filename pattern: {rule['matchFileNames']!r}")

def matches(patterns, value):
    if any(any(c in pattern for c in "[]{}?()") or pattern.lstrip("!").startswith("/") for pattern in patterns):
        sys.exit(f"unsupported finite policy pattern: {patterns!r}")
    positive = [pattern for pattern in patterns if not pattern.startswith("!")]
    negative = [pattern[1:] for pattern in patterns if pattern.startswith("!")]
    return (not positive or any(fnmatch.fnmatchcase(value.lower(), p.lower()) for p in positive)) and not any(
        fnmatch.fnmatchcase(value.lower(), p.lower()) for p in negative
    )

for manager, name, path, dep_type, datasource, expected in (
    ("npm", "prettier", "package.json", "devDependencies", "npm", "npm dependencies"),
    ("pep621", "black", "pyproject.toml", "dependency-groups", "pypi", "Python dependencies"),
    ("gomod", "example/module", "go.mod", "require", "go", "Go dependencies"),
    ("terraform", "hashicorp/aws", "main.tf", "required_provider", "terraform-provider", "Terraform providers"),
):
    for update in ("minor", "patch", "pin", "digest", "major"):
        group = None
        attributes = {"matchManagers": manager, "matchPackageNames": name, "matchDepNames": name, "matchFileNames": path,
                      "matchDepTypes": dep_type, "matchDatasources": datasource, "matchUpdateTypes": update}
        for rule in rules:
            if all(matches(rule[key], value) for key, value in attributes.items() if key in rule):
                if "groupName" in rule:
                    group = rule["groupName"]
        wanted = None if update == "major" else expected
        if group != wanted:
            sys.exit(f"{manager} {name} {update}: effective group {group!r}, expected {wanted!r}")
PYGROUP
# Minimal compares the entire shared policy, excluding only the explicitly
# Node-specific TypeScript hold. Every profile checks that hold's applicability.
python3 - "$repo_root/renovate/default.json" renovate.json "$profile" <<'PYGUARD' ||
import json
import sys


def functional(value):
    if isinstance(value, dict):
        return {key: functional(item) for key, item in value.items() if key != "description"}
    if isinstance(value, list):
        return [functional(item) for item in value]
    return value


def typescript_holds(config):
    return [rule for rule in config["packageRules"] if rule.get("matchPackageNames") == ["typescript"]]


with open(sys.argv[1], encoding="utf-8") as preset_file, open(sys.argv[2], encoding="utf-8") as render_file:
    preset = json.load(preset_file)
    rendered = json.load(render_file)
profile = sys.argv[3]
expected = {"matchManagers": ["npm"], "matchPackageNames": ["typescript"], "allowedVersions": "<7.0.0"}
preset_holds = typescript_holds(preset)
if len(preset_holds) != 1 or functional(preset_holds[0]) != expected:
    sys.exit("published preset TypeScript hold is missing or differs from the expected npm policy")
rendered_holds = typescript_holds(rendered)
if profile in ("web", "webapp", "full", "meta"):
    if len(rendered_holds) != 1 or functional(rendered_holds[0]) != functional(preset_holds[0]):
        sys.exit("Node profile TypeScript hold differs from the preset")
elif rendered_holds:
    sys.exit("non-Node profile unexpectedly renders the TypeScript hold")
if profile == "minimal":
    # Delete exactly the validated Node-only rule, not arbitrary holds.
    preset["packageRules"].remove(preset_holds[0])
    if functional(preset) != functional(rendered):
        sys.exit("published Renovate preset differs from minimal rendered policy")
    if preset.get("vulnerabilityAlerts", {}).get("enabled") is not True or preset.get("osvVulnerabilityAlerts") is not True:
        sys.exit("published Renovate preset must enable both vulnerability feeds")
PYGUARD
    err "published Renovate preset failed policy parity or feed checks"
# The Node runtime hold renders in every profile, because every profile ships
# the composite action's setup-node pin, and it is the preset's hold verbatim
# (#2013). The renovate-config scope proves what it matches.
python3 - "$repo_root/renovate/default.json" renovate.json <<'PYNODEHOLD' ||
import json
import sys

expected = {"matchManagers": ["github-actions", "custom.regex"], "matchDepNames": ["node"], "matchDatasources": ["node-version", "github-releases"], "allowedVersions": "<25"}
configs = [json.load(open(path, encoding="utf-8")) for path in sys.argv[1:3]]
holds = [[rule for rule in config["packageRules"] if rule.get("matchDepNames") == ["node"]] for config in configs]
for label, found in zip(("preset", "render"), holds):
    if len(found) != 1:
        sys.exit(f"{label} carries {len(found)} Node runtime holds, expected 1")
    if {key: value for key, value in found[0].items() if key != "description"} != expected:
        sys.exit(f"{label} Node runtime hold has unexpected matchers: {found[0]}")
if holds[0][0] != holds[1][0]:
    sys.exit("rendered Node runtime hold differs from the preset")
PYNODEHOLD
    err "Node runtime hold is missing or differs from the preset"
if [ "$profile" = "minimal" ]; then
    grep -Fq 'renovate-config-validator --strict --no-global renovate/default.json' "$repo_root/scripts/test-renovate-config.sh" ||
        err "strict shared Renovate preset validation route is missing"
fi
# renovate: datasource=npm depName=renovate
RENOVATE_VALIDATOR_VERSION=45.50.2
if [ "$validation_scope" = "renovate-config" ]; then
    if have npx; then
        run_quiet renovate-config-validator \
            npx --yes --package "renovate@${RENOVATE_VALIDATOR_VERSION}" -- renovate-config-validator --strict ||
            err "rendered renovate.json fails renovate-config-validator --strict"
    else
        err "required tool 'npx' is not installed for strict Renovate configuration validation"
    fi
fi
# CodeRabbit's schema is fetched from coderabbit.ai, so like Renovate's
# validator it runs only in this network-bound scope; ordinary `task verify`
# stays offline. `full` renders the on-request config and `iac` the automatic
# one, so both trigger choices are validated (#1908).
# renovate: datasource=pypi depName=check-jsonschema
CHECK_JSONSCHEMA_VERSION=0.40.0
CODERABBIT_SCHEMA_URL=https://coderabbit.ai/integrations/schema.v2.json
if [ "$validation_scope" = "renovate-config" ] && [ -f .coderabbit.yaml ]; then
    if have uvx; then
        run_quiet coderabbit-schema \
            uvx --from "check-jsonschema==${CHECK_JSONSCHEMA_VERSION}" check-jsonschema \
            --schemafile "$CODERABBIT_SCHEMA_URL" .coderabbit.yaml ||
            err "rendered .coderabbit.yaml fails CodeRabbit's schema"
    else
        err "required tool 'uvx' is not installed for CodeRabbit schema validation"
    fi
fi
# Every profile renders the composite action's setup-node pin, so every profile
# carries the Node runtime hold. Prove with Renovate's own extraction that it
# selects both runtime extractions and nothing else (#2013).
if [ "$validation_scope" = "renovate-config" ]; then
    if have npx; then
        run_quiet renovate-node-hold "$repo_root/scripts/test-renovate-node-hold.sh" . ||
            err "Node runtime hold does not select exactly the runtime pins"
    else
        err "required tool 'npx' is not installed for the Node runtime hold extraction test"
    fi
fi
if [ "$validation_scope" = "renovate-config" ]; then
    if [ "$fail" -ne 0 ]; then
        echo "test-renovate-config (${profile}): FAILED" >&2
        exit 1
    fi
    echo "test-renovate-config (${profile}): PASS"
    exit 0
fi
grep -q '^use_codeql:' .copier-answers.yml || err "answers file does not persist explicit use_codeql intent"
grep -q '^codeql_languages:' .copier-answers.yml || err "answers file does not persist explicit codeql_languages"
suite_runs test:ci-results ||
    err "rendered build workflow does not run the CI result helper regression (test:ci-results)"
[ -x scripts/test-ci-results.sh ] || err "CI result helper regression missing or not executable"
./scripts/test-ci-results.sh >/dev/null || err "rendered CI result helper regression failed"
[ -x scripts/verify-ci-results.sh ] || err "fail-closed CI result helper missing or not executable"
EXPECTED_RESULT=success ./scripts/verify-ci-results.sh check=success security=success >/dev/null ||
    err "rendered CI result helper rejected successful trusted jobs"
if EXPECTED_RESULT=success ./scripts/verify-ci-results.sh check=success security=skipped >"$job_tmp/ci-results-negative.log" 2>&1; then
    dump_log ci-results-negative
    err "rendered CI result helper accepted an unexpectedly skipped trusted job"
fi
for aggregate_workflow in .github/workflows/build.yml .github/workflows/devcontainer-build.yml; do
    [ -f "$aggregate_workflow" ] || continue
    grep -q 'IS_FORK:.*head.repo.full_name != github.repository' "$aggregate_workflow" ||
        err "$aggregate_workflow is missing the explicit untrusted-fork decision"
    grep -q 'untrusted-fork boundary' "$aggregate_workflow" ||
        err "$aggregate_workflow is missing an inline untrusted-fork boundary"
    grep -q 'run: ./scripts/verify-ci-results.sh' "$aggregate_workflow" ||
        err "$aggregate_workflow does not use the tested trusted-event result helper"
    ! grep -q '"success".*"skipped".*||' "$aggregate_workflow" ||
        err "$aggregate_workflow still generically allows both success and skipped"
done
if [ -f .github/workflows/codeql.yml ]; then
    grep -Eq '^use_codeql:[[:space:]]+(true|yes)$' .copier-answers.yml ||
        err "CodeQL workflow rendered without use_codeql=true"
    grep -q 'github.event.repository.private == false' .github/workflows/codeql.yml ||
        err "CodeQL must run automatically on public repositories"
    grep -q 'run: ./scripts/verify-ci-results.sh' .github/workflows/codeql.yml ||
        err "CodeQL aggregate does not use the shared trusted-event helper"
    grep -q 'name: Check deliberate fork skip' .github/workflows/codeql.yml ||
        err "CodeQL aggregate is missing its checkout-free fork diagnostic"
    grep -q 'name: Explain CodeQL Default setup collision on failure' .github/workflows/codeql.yml ||
        err "CodeQL analyze job is missing the Default-setup collision diagnostic step"
    grep -q 'if: failure()' .github/workflows/codeql.yml ||
        err "CodeQL Default-setup collision diagnostic step is missing if: failure()"
    grep -qF 'Settings -> Advanced Security -> CodeQL analysis' .github/workflows/codeql.yml ||
        err "CodeQL Default-setup collision diagnostic step does not name Settings -> Advanced Security -> CodeQL analysis"
    grep -qF 'gh api --method PATCH repos/OWNER/REPO/code-scanning/default-setup -f state=not-configured' .github/workflows/codeql.yml ||
        err "CodeQL Default-setup collision diagnostic step is missing the gh api remediation command"
    grep -qF 'gh workflow enable codeql.yml' .github/workflows/codeql.yml ||
        err "CodeQL Default-setup collision diagnostic step does not mention re-enabling codeql.yml"
    grep -qF 'Settings → Advanced Security → CodeQL analysis' docs/CHECKLIST.md ||
        err "docs/CHECKLIST.md does not name Settings → Advanced Security → CodeQL analysis when use_codeql=true"
    grep -qF 'gh api --method PATCH repos/OWNER/REPO/code-scanning/default-setup -f state=not-configured' docs/CHECKLIST.md ||
        err "docs/CHECKLIST.md is missing the CodeQL Default setup note when use_codeql=true"
    grep -qF 'gh workflow enable codeql.yml' docs/CHECKLIST.md ||
        err "docs/CHECKLIST.md does not mention re-enabling codeql.yml when use_codeql=true"
    grep -qF 'Settings → Advanced Security → CodeQL analysis' docs/architecture/security.md ||
        err "docs/architecture/security.md does not name Settings → Advanced Security → CodeQL analysis when use_codeql=true"
    grep -qF 'gh api --method PATCH repos/OWNER/REPO/code-scanning/default-setup -f state=not-configured' docs/architecture/security.md ||
        err "docs/architecture/security.md is missing the CodeQL Default setup note when use_codeql=true"
    grep -qF 'gh workflow enable codeql.yml' docs/architecture/security.md ||
        err "docs/architecture/security.md does not mention re-enabling codeql.yml when use_codeql=true"
    # A `continue-on-error: true` on the analyze job or step makes
    # needs.analyze.result report `success`, which satisfies EXPECTED_RESULT and
    # turns `codeql-verify` — a REQUIRED check — green with no SAST having run.
    # Deliberately blunt: no step in this workflow has a legitimate reason to
    # continue on error, so adding one should require changing this assertion.
    ! grep -q 'continue-on-error' .github/workflows/codeql.yml ||
        err "codeql.yml uses continue-on-error; the analyze result can then pass without SAST running"
    # Without merge_group, a required codeql-verify never reports at head-of-queue
    # and merge-queue entries hang until the check timeout expires.
    grep -q 'merge_group:' .github/workflows/codeql.yml ||
        err "codeql.yml has no merge_group trigger but codeql-verify is a required check"
    answer_languages="$(sed -n '/^codeql_languages:/,/^[^[:space:]-]/p' .copier-answers.yml)"
    for language in javascript-typescript python; do
        answer_has=false
        workflow_has=false
        grep -q -- "- ${language}" <<<"$answer_languages" && answer_has=true
        grep -q -- "- ${language}" .github/workflows/codeql.yml && workflow_has=true
        [ "$answer_has" = "$workflow_has" ] ||
            err "CodeQL workflow matrix does not match recorded language '${language}'"
    done
    grep -q '"context": "codeql-verify"' '.github/Branch Protection Ruleset - Protect Main.json' ||
        err "supported-stack ruleset must require codeql-verify"
else
    grep -Eq '^use_codeql:[[:space:]]+(false|no)$' .copier-answers.yml ||
        err "CodeQL workflow omitted without use_codeql=false"
    ! grep -q 'actions/workflows/codeql.yml' README.md ||
        err "README advertises CodeQL while use_codeql=false"
    grep -q 'CodeQL is deliberately omitted' docs/architecture/security.md ||
        err "security docs do not record the deliberate CodeQL omission"
    grep -qF 'Settings → Advanced Security → CodeQL analysis' docs/CHECKLIST.md ||
        err "docs/CHECKLIST.md does not name Settings → Advanced Security → CodeQL analysis when use_codeql=false"
    grep -qF 'gh api --method PATCH repos/OWNER/REPO/code-scanning/default-setup -f state=not-configured' docs/CHECKLIST.md ||
        err "docs/CHECKLIST.md is missing the CodeQL Default setup note when use_codeql=false"
    grep -qF 'gh workflow enable codeql.yml' docs/CHECKLIST.md ||
        err "docs/CHECKLIST.md does not mention re-enabling codeql.yml when use_codeql=false"
    grep -qF 'Settings → Advanced Security → CodeQL analysis' docs/architecture/security.md ||
        err "docs/architecture/security.md does not name Settings → Advanced Security → CodeQL analysis when use_codeql=false"
    grep -qF 'gh api --method PATCH repos/OWNER/REPO/code-scanning/default-setup -f state=not-configured' docs/architecture/security.md ||
        err "docs/architecture/security.md is missing the CodeQL Default setup note when use_codeql=false"
    grep -qF 'gh workflow enable codeql.yml' docs/architecture/security.md ||
        err "docs/architecture/security.md does not mention re-enabling codeql.yml when use_codeql=false"
    ! grep -q '"context": "codeql-verify"' '.github/Branch Protection Ruleset - Protect Main.json' ||
        err "ruleset requires codeql-verify but this profile has no CodeQL workflow"
fi

case "$profile" in
full)
    [ -f .github/workflows/snyk-scheduled.yml ] || err "weekly Snyk workflow did not render"
    grep -q '23 6 \* \* 0' .github/workflows/snyk-scheduled.yml || err "weekly Snyk cron is incorrect"
    # The workflow_run fork guard is an App-token trust boundary: the branch
    # name routes board writes and is attacker-chosen on forks, so only the
    # head repository establishes trust. Without this pin, removing the guard
    # would leave verify green.
    grep -q "workflow_run.head_repository.full_name == github.repository" \
        .github/workflows/project-automation.yml ||
        err "project-automation.yml lost the workflow_run head-repository fork guard"
    # Same boundary on the review path: a fork PR's review must not move the card.
    review_clause=$(grep -A1 "github.event_name != 'pull_request_review' ||" \
        .github/workflows/project-automation.yml || true)
    case "$review_clause" in
    *"pull_request.head.repo.full_name == github.repository"*) ;;
    *) err "project-automation.yml lost the pull_request_review head-repository fork guard" ;;
    esac
    # GitHub withholds the App key from Dependabot-actor pull_request runs, so
    # the job must skip them rather than fail minting a token.
    grep -q "github.actor != 'dependabot\[bot\]'" \
        .github/workflows/project-automation.yml ||
        err "project-automation.yml lost the Dependabot-actor pull_request guard"
    # Approving is not a repo permission, so Ready to Merge also needs a trusted reviewer.
    grep -q "github.event.review.author_association" \
        .github/workflows/project-automation.yml ||
        err "project-automation.yml lost the review author_association pre-filter"
    # The real authorization: association is not permission, so the write itself
    # requires GitHub's own reviewDecision to say the PR is approved.
    grep -q 'REVIEW_DECISION" != "APPROVED"' \
        .github/workflows/project-automation.yml ||
        err "project-automation.yml lost the reviewDecision==APPROVED authorization check"
    ;;
meta)
    [ -f .github/workflows/snyk-scheduled.yml ] || err "daily Snyk workflow did not render"
    grep -q '23 6 \* \* \*' .github/workflows/snyk-scheduled.yml || err "daily Snyk cron is incorrect"
    ;;
*)
    [ ! -f .github/workflows/snyk-scheduled.yml ] || err "Snyk workflow rendered despite default schedule=off"
    ;;
esac
if [ -f .github/workflows/snyk-scheduled.yml ]; then
    grep -q 'workflow_dispatch:' .github/workflows/snyk-scheduled.yml || err "scheduled Snyk workflow needs manual dispatch"
    ! grep -q '^  pull_request:\|^  push:' .github/workflows/snyk-scheduled.yml || err "scheduled Snyk workflow must not scan PRs or pushes"
    grep -q 'SNYK_TOKEN' .github/workflows/snyk-scheduled.yml || err "scheduled Snyk workflow is missing token wiring"
    grep -q 'remote-repo-url' .github/workflows/snyk-scheduled.yml || err "scheduled Snyk workflow must identify public repository context"
    grep -q 'matrix.scan' .github/workflows/snyk-scheduled.yml || err "scheduled Snyk workflow must run SAST and SCA"
fi

# Scheduled audit remediation (harmon-init#392): the workflow, its task, and its
# helper render for Node profiles (pnpm-workspace.yaml present) and nowhere
# else. The workflow mints the CI App token, so it must never carry
# workflow_dispatch (see docs/architecture/security.md).
sa_workflow=".github/workflows/security-audit-fix.yml"
if [ -f pnpm-workspace.yaml ]; then
    [ -f "$sa_workflow" ] || err "$sa_workflow did not render for a Node profile"
    [ -x scripts/security-audit-fix.sh ] || err "scripts/security-audit-fix.sh missing or not executable (Node profile)"
    grep -qE '^  security:audit:fix:' Taskfile.yml || err "security:audit:fix task did not render for a Node profile"
    [ -x scripts/security-audit.sh ] || err "Node allowance-aware audit helper missing"
    jq -e '.allowances == []' .security-audit-allowances.json >/dev/null || err "allowances must be seeded empty"
    grep -qF './scripts/security-audit.sh' Taskfile.yml || err "security:audit must use the allowance-aware helper"
    grep -q 'pnpm audit --audit-level=high' scripts/security-audit.sh || err "audit helper must preserve the high gate"
    grep -qF 'task security:audit:fix' pnpm-workspace.yaml || err "pnpm-workspace.yaml must point at task security:audit:fix, not raw pnpm audit --fix"
    if [ -f "$sa_workflow" ]; then
        ! grep -qE '^[[:space:]]+workflow_dispatch:' "$sa_workflow" || err "$sa_workflow mints an App token and must not have workflow_dispatch"
        grep -q 'repository_dispatch:' "$sa_workflow" || err "$sa_workflow has no manual (repository_dispatch) trigger"
        grep -q '^concurrency:' "$sa_workflow" || err "$sa_workflow needs one concurrency group"
        # Only a pnpm finding may run the fix: on a Node + Python profile
        # task security:audit also fails for a Python-only finding.
        grep -q "if: steps.node-audit.outcome == 'failure'" "$sa_workflow" ||
            err "$sa_workflow's fix step must key on the Node-only audit step, not task security:audit"
        grep -q 'run: ./scripts/security-audit.sh' "$sa_workflow" ||
            err "$sa_workflow has no Node-only audit step for the fix to key on"
        grep -qE '^[[:space:]]+lint-tools: "true"' "$sa_workflow" ||
            err "$sa_workflow's audit job must pass lint-tools: \"true\" so the setup action installs yq"
    fi
    sa_setup=".github/actions/setup/action.yml"
    if [ -f "$sa_setup" ]; then
        grep -qE '^[[:space:]]+YQ_VERSION=' "$sa_setup" ||
            err "$sa_setup does not install the pinned yq for a Node profile (security-audit-fix needs it)"
        grep -q 'yq_sha256=' "$sa_setup" ||
            err "$sa_setup installs yq without its pinned checksum for a Node profile"
    else
        err "$sa_setup missing — security-audit-fix's audit job uses it to install yq"
    fi
else
    [ ! -f "$sa_workflow" ] || err "$sa_workflow rendered for a profile without Node"
    [ ! -e scripts/security-audit.sh ] || err "audit helper rendered without Node"
    [ ! -e .security-audit-allowances.json ] || err "allowance seed rendered without Node"
    [ ! -e scripts/security-audit-fix.sh ] || err "scripts/security-audit-fix.sh rendered for a profile without Node"
    ! grep -qE '^  security:audit:fix:' Taskfile.yml || err "security:audit:fix task rendered for a profile without Node"
fi

# ── 1c. CODEOWNERS names a principal GitHub will actually accept ────
# `code_owner` defaults to the human author, NOT github_org: GitHub rejects a
# bare org ("Unknown owner"), which silently makes require-code-owner-review
# match nobody. The `full` profile renders with github_org=test-org, so this
# also proves the default does not follow the org.
if [ -f .github/CODEOWNERS ]; then
    grep -Fxq '* @evanharmon1' .github/CODEOWNERS ||
        err "CODEOWNERS does not name the author as owner: $(cat .github/CODEOWNERS)"
fi

# ── 1d. Python audit is fail-closed and audits the locked graph ─────
# The previous form piped `uv pip compile` through process substitution, so a
# failed resolve produced an empty requirements file and a green audit.
# Keyed on pyproject.toml, NOT a use_python answer: `when: false` questions are
# computed, and copier does not persist them to .copier-answers.yml.
if [ -f pyproject.toml ]; then
    [ -x scripts/python-audit.sh ] || err "python-audit.sh missing or not executable"
    grep -q './scripts/python-audit.sh' Taskfile.yml ||
        err "security:audit does not call the fail-closed python audit helper"
    ! grep -q 'pip-audit .*--requirement <(' Taskfile.yml ||
        err "security:audit still resolves requirements through process substitution"
    grep -q 'uv export' scripts/python-audit.sh ||
        err "python-audit.sh must audit the locked graph, not a fresh resolve"
    grep -q -- '--all-groups\|--group dev' scripts/python-audit.sh ||
        err "python-audit.sh must include development dependencies"
    grep -q 'pip-audit==' scripts/python-audit.sh ||
        err "python-audit.sh must pin pip-audit"
fi

# ── 1e. Renovate can see the pins the template actually ships ───────
# foreman's taskfiles/foreman.yml carries the `# renovate:`-annotated
# FOREMAN_VERSION pin in `FOO_VERSION: x.y.z` form; without a Taskfile
# manager it rots invisibly in every generated repo.
if grep -q '^use_foreman:[[:space:]]*\(true\|yes\)$' .copier-answers.yml; then
    # Anchor on the managerFilePatterns entry, not on "Taskfile" or the
    # `FOO_VERSION: ` matchString: both also appear in this manager's own
    # description (and "Taskfile" in other managers' patterns), so grepping for
    # those silently passes even when the manager is gutted.
    grep -q 'taskfiles\\\\/' renovate.json ||
        err "renovate.json has no Taskfile manager for the shipped FOO_VERSION pins"
fi

# ── 2. No unrendered Copier variables leaked into output ────────────
# Go-task {{.VAR}} and GitHub Actions ${{ }} are legitimate; copier answer
# variables are not. Check both old-style and v3 custom delimiters.
leaks=$(grep -rEl '\{\{ (project_|author_|organization|repo_url|github_org|current_)|\[\[ (project_|author_|organization|repo_url|github_org|current_)' \
    --exclude-dir=.git . 2>/dev/null || true)
if [ -n "$leaks" ]; then
    err "unrendered template variables found in: ${leaks}"
fi

# ── 3. Rendered workflows are valid (actionlint) ────────────────────
STRICT_WORKFLOWS="${STRICT_WORKFLOWS:-1}"
if [ -d .github/workflows ]; then
    if have actionlint; then
        # Same exclusion the generated Taskfile's lint:actions uses — the
        # project-automation/claude workflows intentionally single-quote
        # GraphQL queries and jq expressions containing '$var'.
        if ! (SHELLCHECK_OPTS="--exclude=SC2016" actionlint); then
            if [ "$STRICT_WORKFLOWS" = "1" ]; then
                err "actionlint failed on rendered workflows"
            else
                echo "WARN: actionlint failed on rendered workflows (non-blocking until template workflows are rewritten)"
            fi
        fi
    else
        required actionlint "workflow lint" || fail=1
    fi

    if grep -Rqs 'step-security/harden-runner' .github/workflows; then
        err "rendered workflows include paid-only StepSecurity private-repo integration by default"
    fi

    for workflow in claude-plan.yml claude-implement.yml claude-review.yml; do
        if [ -f ".github/workflows/$workflow" ] &&
            ! grep -Fq "tr '[:upper:]' '[:lower:]'" ".github/workflows/$workflow"; then
            err "$workflow does not normalize GitHub login case before sender authorization"
        fi
    done

    # claude-implement watches the checks/status rollup with its narrow App
    # token. Private repos need all three read grants on that exact token and on
    # the App itself, for personal and organisation installations alike.
    if [ -f .github/workflows/claude-implement.yml ]; then
        if have yq; then
            # Audit both the rendered template and the root dogfood workflow.
            for token_workflow in .github/workflows/claude-implement.yml \
                "$repo_root/.github/workflows/claude-implement.yml"; do
                yq -o=json '.' "$token_workflow" |
                    jq -e '[.jobs[].steps[]? | select(.id == "app-token")] |
                        length == 1 and
                        .[0].with["permission-checks"] == "read" and
                        .[0].with["permission-statuses"] == "read" and
                        .[0].with["permission-actions"] == "read"' >/dev/null ||
                    err "$token_workflow: App token must request checks/statuses/actions read"
            done
        else
            required yq "claude-implement App token permission audit" || fail=1
        fi
        jq -e '.default_permissions.checks == "read" and
            .default_permissions.statuses == "read" and
            .default_permissions.actions == "read"' .github/github-app-manifest.json >/dev/null ||
            err "GitHub App manifest must grant checks/statuses/actions read"
    fi

    # Every checkout must set `persist-credentials: false`. Without it,
    # actions/checkout leaves the job's GITHUB_TOKEN in .git/config, where any
    # later step — including anything reachable from test code or a transitive
    # dependency — can read and reuse it.
    #
    # PARSED, not grepped. Counting `persist-credentials: false` occurrences is
    # a false pass: claude-implement.yml documents its exception in a comment
    # containing that exact string, so a checkout with no guard at all scored as
    # guarded. Any comment or unrelated `with:` block could mask a real gap the
    # same way.
    #
    # The legitimate exceptions are named, and must still prove their shape.
    # An earlier version allowed any checkout that set `token:` — too loose:
    # `token: ${{ github.token }}` is the DEFAULT token spelled out, and
    # actions/checkout persists it just the same, so that rule would have waved
    # through exactly what it exists to catch. Only the three Claude workflows
    # may omit the guard, each for exactly one checkout using the minted App
    # token: claude-implement.yml must persist it so Claude's `git push` can
    # authenticate, and claude-review.yml / claude-plan.yml must persist it
    # because claude-code-action's tag mode `git fetch`es the PR head branch
    # before configuring its own git auth (anthropics/claude-code-action#1236),
    # which fails on a private repo with no persisted credential.
    if have yq; then
        # This is a security audit, so it must fail CLOSED. An earlier version
        # ended each query with `|| echo 0`, which turned any evaluator error
        # into "zero unguarded checkouts" — a clean pass having scanned nothing.
        # Also assert the implementation: `yq` is two different programs, and
        # the Python one (kislyuk) does not understand these expressions, so it
        # would error on every workflow and, before this, pass everything.
        if ! grep -q 'github.com/mikefarah/yq' < <(yq --version 2>&1); then
            err "yq on PATH is not mikefarah/yq — the checkout audit cannot evaluate: $(yq --version 2>&1 | sed -n '1p')"
        else
            yq_count() { # FILE EXPR -> count, or non-zero with the error on stderr
                _yqc_out=$(yq -r "$2" "$1" 2>&1) || {
                    printf '%s\n' "$_yqc_out" >&2
                    return 1
                }
                case "$_yqc_out" in
                '' | *[!0-9]*)
                    printf 'non-numeric result: %s\n' "$_yqc_out" >&2
                    return 1
                    ;;
                esac
                printf '%s' "$_yqc_out"
            }

            while IFS= read -r -d '' workflow; do
                if ! unguarded=$(yq_count "$workflow" '
                    [ .jobs[]?.steps[]?
                      | select((.uses // "") | test("actions/checkout@"))
                      | select(.with."persist-credentials" != false)
                    ] | length
                '); then
                    err "$(basename "$workflow"): checkout audit could not evaluate the workflow (see above)"
                    continue
                fi
                allowed=0
                case "$(basename "$workflow")" in
                claude-implement.yml | claude-review.yml | claude-plan.yml)
                    # Exactly ONE checkout per workflow may claim this
                    # exemption. Match the token expression exactly: these
                    # workflows mint two App tokens (`app-token` and
                    # `app-token-projects`), so a substring test would exempt
                    # either.
                    if ! exempt=$(yq_count "$workflow" '
                        [ .jobs[]?.steps[]?
                          | select((.uses // "") | test("actions/checkout@"))
                          | select(.with."persist-credentials" != false)
                          | select((.with.token // "") == "${{ steps.app-token.outputs.token }}")
                        ] | length
                    '); then
                        err "$(basename "$workflow"): could not evaluate the exemption query (see above)"
                        continue
                    fi
                    if [ "$exempt" -gt 1 ]; then
                        err "$(basename "$workflow"): ${exempt} checkouts claim the single documented persisted-credentials exception"
                    fi
                    [ "$exempt" -ge 1 ] && allowed=1
                    ;;
                esac
                if [ "$unguarded" -gt "$allowed" ]; then
                    err "$(basename "$workflow"): $((unguarded - allowed)) checkout step(s) persist credentials without setting persist-credentials:false"
                fi
            done < <(find .github/workflows -maxdepth 1 \( -name '*.yml' -o -name '*.yaml' \) -print0 2>/dev/null)
        fi
    else
        required yq "checkout persist-credentials audit" || fail=1
    fi
fi

# ── 3b. Rendered JS/TS/JSON is Prettier-clean (node projects) ────────
# A generated repo runs `prettier --check` in its own lint:prettier; if the
# template's RENDERED output isn't already clean, the consumer's very first
# `task verify` fails (recurring example: jinja-bracketed workflow YAML, now
# handed to yamllint via .prettierignore). Catch that here. Explicit options
# match the shipped prettier-config-standard (singleQuote, no-semi,
# trailing-comma none, width 100) so no config package needs installing; the
# rendered .prettierignore (YAML->yamllint, Markdown->markdownlint) is honored.
if [ -f prettier.config.cjs ] && have npx; then
    if ! npx --yes prettier@3 --no-config --single-quote --no-semi \
        --trailing-comma none --print-width 100 --check . >/dev/null 2>&1; then
        err "rendered output is not Prettier-clean — a consumer's first 'task verify' would fail (run: npx prettier --check . in the render)"
    fi
fi

# ── 3c. Rendered Markdown is markdownlint-clean ─────────────────────
# Markdown is excluded from prettier (.prettierignore hands it to markdownlint),
# and nothing else above covers it — so a rendered .md that breaks a markdownlint
# rule (a jinja emitting a bad heading level, list, or fenced block) ships and
# only fails when a consumer runs `task lint:markdown`. Run markdownlint-cli2 in
# CHECK mode with the same globs as that target — NOT `task lint:markdown`, which
# runs `--fix` (it would mutate the render and mask issues). The rendered
# .markdownlint(.json/.jsonc) config is auto-discovered.
if have npx; then
    # Take the version from the RENDERED scripts/markdownlint.sh rather than
    # repeating it, so this check and the shipped script can never disagree
    # about which markdownlint the project is linted with.
    md_version="$(sed -n 's/^MARKDOWNLINT_VERSION=//p' scripts/markdownlint.sh)"
    [ -n "$md_version" ] || err "rendered scripts/markdownlint.sh has no MARKDOWNLINT_VERSION pin"
    if ! md_out=$(npx --yes "markdownlint-cli2@${md_version}" '**/*.md' '#.claude/**' '#.agents/skills/**' '#_bmad/**' '#**/node_modules/**' '#dist/**' '#.worktrees/**' '#**/.terraform/**' '#**/.venv/**' '#**/.task/**' 2>&1); then
        printf '%s\n' "$md_out" >&2
        err "rendered Markdown fails markdownlint"
    fi
else
    required npx "rendered Markdown lint (markdownlint-cli2 via npx)" || fail=1
fi

# ── 4. Rendered YAML is valid (yamllint, errors only) ───────────────
if have yamllint; then
    yamllint --no-warnings . || err "yamllint errors in rendered output"
else
    required yamllint "rendered YAML check" || fail=1
fi

# ── 5. Rendered lefthook config parses ──────────────────────────────
if [ -f lefthook.yml ]; then
    if have lefthook; then
        lefthook dump >/dev/null || err "rendered lefthook.yml does not parse"
    else
        required lefthook "lefthook config check" || fail=1
    fi
fi

# ── 6. Rendered shell scripts pass shellcheck + shfmt ────────────────
# .devcontainer only exists when the devcontainer answer is on; a missing dir
# would make `find` (and, via pipefail + set -e, the whole script) fail silently.
shell_dirs="scripts"
[ -d .claude/hooks ] && shell_dirs="$shell_dirs .claude/hooks"
[ -d .devcontainer ] && shell_dirs="$shell_dirs .devcontainer"
# shellcheck disable=SC2086
shell_files=$(find $shell_dirs -name '*.sh' -type f 2>/dev/null | tr '\n' ' ')
if [ -n "$shell_files" ]; then
    if have shellcheck; then
        # shellcheck disable=SC2086
        shellcheck --severity=error $shell_files || err "shellcheck failed on rendered scripts"
    else
        required shellcheck "rendered script lint" || fail=1
    fi
    if have shfmt; then
        # shellcheck disable=SC2086
        shfmt -d $shell_files || err "shfmt failed on rendered scripts"
    fi
    # A rendered script with a shebang must ship executable — else the generated
    # repo's lifecycle hooks / `task` callers can't run it, and repos on the
    # legacy node hygiene-check fail their own lint:hygiene on first commit.
    # Safe to check the on-disk bit here: the render lands on the local FS where
    # this test runs (not a fileMode-losing devcontainer mount).
    for sf in $shell_files; do
        [ "$(head -c 2 "$sf" 2>/dev/null)" = "#!" ] || continue
        [ -x "$sf" ] || err "rendered shell script is not executable: $sf"
    done
fi

# ── 7. Rendered JSON files parse (devcontainer.json is JSONC — skipped) ──
json_fail=0
while IFS= read -r jf; do
    case "$jf" in
    *devcontainer.json) continue ;;
    esac
    if ! python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$jf" 2>/dev/null; then
        err "invalid JSON in rendered file: $jf"
        json_fail=1
    fi
done < <(find . -name '*.json' -not -path './.git/*' -not -path './node_modules/*' 2>/dev/null)
[ "$json_fail" -eq 0 ] && echo "JSON: all rendered .json files parse"

# ── 8. Devcontainer configs are readable by the devcontainers CLI ───
# This check only needs the static JSONC, but `read-configuration` 0.87+ shells
# out to the docker binary anyway (probing for an existing container). Pointing
# it at a no-op keeps the check daemon-independent, the same trick and reasoning
# as scripts/devcontainer-assert.sh's unit mode: a stopped or wedged runtime
# cannot stall it, and — unlike the daemon probe this replaced — it no longer
# has to skip the check to stay safe. The timeout is a backstop on the CLI
# itself; `true` cannot hang, so it should never fire.
#
# `true` is passed bare rather than as /usr/bin/true (which is what the assert
# script hardcodes): the CLI resolves the name on PATH, and a distro that keeps
# coreutils outside /usr/bin — NixOS, say — would otherwise fail every
# devcontainer-enabled profile here, on a check that used to pass.
if [ -d .devcontainer ]; then
    if ! have devcontainer; then
        required devcontainer "devcontainer config check" || fail=1
    elif [ -z "$timeout_bin" ]; then
        required timeout "devcontainer config check" || fail=1
    else
        for cfg in .devcontainer/devcontainer.json .devcontainer/dev/devcontainer.json .devcontainer/agent/devcontainer.json; do
            [ -f "$cfg" ] || continue
            "$timeout_bin" -k 5 60 devcontainer read-configuration \
                --docker-path true \
                --workspace-folder . --config "$cfg" >/dev/null ||
                err "devcontainer read-configuration failed for $cfg"
        done
    fi
fi

# ── 9. Meta files rendered when enabled ─────────────────────────────
if [ "$profile" = "meta" ]; then
    [ -f ".meta/Code Project - Smoke Test.bunch" ] || err "Bunch file missing from .meta/"
    [ -f ".meta/Smoke Test.md" ] || err "Obsidian note missing from .meta/"
fi

# ── 9a. No copier answer leaks one machine's absolute home path ─────
# A `/Users/<name>` or `/home/<name>` literal in rendered output is a default
# that only resolves on the maintainer's laptop (issue #552). Home-relative
# paths belong in the answers as `~/...`, expanded at run time by the script
# that consumes them. Runs for every profile: the leak this caught lived behind
# `when: false` answers that are never prompted, so nothing else would surface
# it.
# Two exemptions, both structural rather than stylistic:
#   /home/vscode/  — the devcontainer's own in-container home, identical for
#                    every consumer, so it is not machine-specific at all.
#   .copier-answers.yml — copier records the template source in `_src_path`,
#                    and this harness renders from a local checkout. Real
#                    consumers get the repository URL there.
home_leaks="$(grep -rIn -E '(/Users/|/home/)[A-Za-z0-9._-]+/' . \
    --exclude-dir=.git --exclude=.copier-answers.yml |
    grep -v '/home/vscode/' || true)"
if [ -n "$home_leaks" ]; then
    printf '%s\n' "$home_leaks" >&2
    err "rendered output contains an absolute home path (see above) — use a ~-relative copier default"
fi

# Exercise the actual rendered project/preview workflow shell, with offline
# same-number cross-repository, stale-head and alias-collision fixtures.
bash scripts/test-workflow-automation.sh >/dev/null ||
    err "rendered workflow automation tests failed"

if [ "$profile" = "full" ] || [ "$profile" = "minimal" ]; then
    # Exercise the rendered field-creation guards against stubbed gh, including
    # a personal-account run that actually creates a field. No live API calls.
    bash scripts/test-setup-github-project.sh >/dev/null ||
        err "rendered project field reconciliation tests failed"
fi

# ── 9b. docs/project-management.md rendered per project_management answer ──
# Two mutually-exclusive conditional-named source files share the rendered name
# docs/project-management.md; assert the right one lands (and none does when the
# answer is 'none') so a broken filename condition can't ship silently.
case "$profile" in
full) # project_management=github; github_org=test-org (an org repo)
    [ -f docs/project-management.md ] || err "GitHub project-management.md missing from docs/"
    grep -q 'Not planned' docs/project-management.md || err "GitHub project-management.md missing expected content"
    # project_management=github → the project-setup script + task render
    # (shellcheck at step 6 and `task --list-all` at step 1 then validate them)
    [ -f scripts/setup-github-project.sh ] || err "scripts/setup-github-project.sh did not render for project_management=github"
    # project_management=github → the repo label-setup script renders
    [ -f scripts/setup-github-labels.sh ] || err "scripts/setup-github-labels.sh did not render for project_management=github"
    # use_foreman=true → the arming/lifecycle label rows ARE documented, and the
    # foreman-off caveat about the generated harness table is absent (the
    # `minimal` profile asserts the mirror image of both).
    grep -q '^| `foreman:' docs/project-management.md ||
        err "project-management.md omits the foreman:* label rows with use_foreman=true"
    ! grep -q 'Foreman is not enabled in this repository' docs/project-management.md ||
        err "project-management.md carries the foreman-off caveat with use_foreman=true"
    # org + github → the org issue-fields + issue-types scripts render too
    [ -f scripts/setup-github-issue-fields.sh ] || err "scripts/setup-github-issue-fields.sh did not render for github+org"
    # The org issue-field reconciliation talks to a public-preview REST API, so
    # its stubbed unit test is the only thing that exercises it. It renders only
    # in this profile, so run it here rather than from the root Taskfile. It
    # needs bash and jq only — deliberately NOT gated on `task`, or it would skip
    # silently on a machine without it and let a destructive regression through.
    ./scripts/test-setup-github-issue-fields.sh >/dev/null ||
        err "rendered org issue-field reconciliation tests failed"
    [ -f scripts/setup-github-issue-types.sh ] || err "org-gated scripts/setup-github-issue-types.sh did not render"
    # The agent vocabulary is not a label/field pair here: it moved to
    # registry-driven suggest:/claim: labels (checked by test:registry-drift),
    # and the Agent field is retired (#662). The Layer/Domain taxonomy is
    # likewise label-only now (#875) — both fields are retired, and the
    # `layer:`/`domain:` label families in setup-github-labels.sh are their
    # only surface, with no paired field vocabulary left to drift against.
    # The rendered issue-field script must not recreate any of the three.
    # Project field-creation mutations are checked by the rendered
    # test-setup-github-project.sh on a personal-account run that creates Product.
    ! grep -q 'create_field "Agent"' scripts/setup-github-issue-fields.sh ||
        err "rendered setup-github-issue-fields.sh recreates the retired Agent field (#662)"
    ! grep -q 'create_field "Domain"' scripts/setup-github-issue-fields.sh ||
        err "rendered setup-github-issue-fields.sh recreates the retired Domain field (#875)"
    ! grep -q 'create_field "Layer"' scripts/setup-github-issue-fields.sh ||
        err "rendered setup-github-issue-fields.sh recreates the retired Layer field (#875)"
    # project_management=github → the classification workflows render, and an
    # organization repository reconciles MONTHLY (#1450): the cadence lives only
    # in the template's owner-type branch, so assert the org side renders it.
    for wf in classification-reconcile classification-event; do
        [ -f ".github/workflows/$wf.yml" ] || err "$wf.yml did not render for project_management=github"
    done
    grep -qxF '    - cron: "37 6 1 * *"' .github/workflows/classification-reconcile.yml ||
        err "classification-reconcile.yml does not reconcile monthly on an organization repository"
    ! grep -qxF '    - cron: "37 6 * * *"' .github/workflows/classification-reconcile.yml ||
        err "classification-reconcile.yml reconciles daily on an organization repository"
    ;;
minimal) # project_management=github on a PERSONAL account, use_foreman=false
    [ -f docs/project-management.md ] || err "GitHub project-management.md missing from docs/"
    grep -q 'Not planned' docs/project-management.md || err "GitHub project-management.md missing expected content"
    grep -qF '**Area** — which codebase subsystem the work lives in (the *solution*' docs/project-management.md ||
        err "project-management.md omits the area: solution-space label-family guidance"
    grep -qF 'At most one each of `area:`/`domain:`/`layer:` per issue' docs/project-management.md ||
        err "project-management.md omits the area/domain/layer cardinality guidance"
    grep -qF '**Tier** — the model-routing stratum an issue runs at.' docs/project-management.md ||
        err "project-management.md omits the tier: label-family guidance"
    grep -qF '**Strategy** — the primary topology/workflow axis' docs/project-management.md ||
        err "project-management.md omits the strategy: label-family guidance"
    [ -f scripts/setup-github-project.sh ] || err "scripts/setup-github-project.sh did not render for project_management=github"
    [ -f scripts/setup-github-labels.sh ] || err "scripts/setup-github-labels.sh did not render for project_management=github"
    # Personal account -> the org-only scripts must stay out.
    [ ! -f scripts/setup-github-issue-fields.sh ] || err "setup-github-issue-fields.sh rendered for a personal-account profile"
    [ ! -f scripts/setup-github-issue-types.sh ] || err "org-gated setup-github-issue-types.sh rendered for personal-repo profile '$profile'"
    # use_foreman=false -> the doc must not document arming labels this repo
    # never provisions, and must say why the GENERATED harness table still has
    # a Foreman adapter column (that table is registry-rendered and identical
    # in every profile by design — test:registry-docs depends on it).
    ! grep -q '^| `foreman:' docs/project-management.md ||
        err "project-management.md documents foreman:* labels with use_foreman=false"
    grep -q 'Foreman is not enabled in this repository' docs/project-management.md ||
        err "project-management.md does not explain the registry's Foreman adapter column with use_foreman=false"
    # use_release_please=false -> no autorelease:* row either.
    ! grep -q '^| `autorelease: ' docs/project-management.md ||
        err "project-management.md documents autorelease:* labels with use_release_please=false"
    # Personal account → the classification workflows render and reconcile
    # DAILY (the mirror image of the `full` assertion, #1450).
    for wf in classification-reconcile classification-event; do
        [ -f ".github/workflows/$wf.yml" ] || err "$wf.yml did not render for project_management=github"
    done
    grep -qxF '    - cron: "37 6 * * *"' .github/workflows/classification-reconcile.yml ||
        err "classification-reconcile.yml does not reconcile daily on a personal-account repository"
    ! grep -qxF '    - cron: "37 6 1 * *"' .github/workflows/classification-reconcile.yml ||
        err "classification-reconcile.yml reconciles monthly on a personal-account repository"
    ;;
meta) # project_management=linear
    [ -f docs/project-management.md ] || err "Linear project-management.md missing from docs/"
    grep -qx '# Linear' < <(head -1 docs/project-management.md) || err "Linear project-management.md not titled 'Linear'"
    grep -q 'TODO' docs/project-management.md || err "Linear project-management.md missing TODO marker"
    [ ! -f scripts/setup-github-labels.sh ] || err "setup-github-labels.sh rendered but project_management!=github for profile '$profile'"
    [ ! -f scripts/setup-github-issue-fields.sh ] || err "setup-github-issue-fields.sh rendered but project_management!=github for profile '$profile'"
    for wf in classification-reconcile classification-event; do
        [ ! -f ".github/workflows/$wf.yml" ] || err "$wf.yml rendered but project_management!=github for profile '$profile'"
    done
    ;;
*) # project_management=none — neither the doc nor the project-setup scripts render
    [ ! -f docs/project-management.md ] || err "docs/project-management.md present but project_management=none for profile '$profile'"
    [ ! -f scripts/setup-github-project.sh ] || err "setup-github-project.sh rendered but project_management=none for profile '$profile'"
    # The label script is gated on `project_management == 'github' OR
    # use_foreman`: foreman's arming labels are human inputs the CLI never
    # auto-creates, so a foreman repo needs the script regardless of its
    # project-management answer. `iac` is the pm=none + use_foreman=true case.
    if [ "$profile" = "iac" ]; then
        [ -f scripts/setup-github-labels.sh ] || err "setup-github-labels.sh missing: use_foreman=true needs the arming-label setup even with project_management=none"
    else
        [ ! -f scripts/setup-github-labels.sh ] || err "setup-github-labels.sh rendered but project_management=none and use_foreman=false for profile '$profile'"
    fi
    [ ! -f scripts/setup-github-issue-fields.sh ] || err "setup-github-issue-fields.sh rendered but project_management=none for profile '$profile'"
    [ ! -f scripts/setup-github-issue-types.sh ] || err "org-gated setup-github-issue-types.sh rendered for personal-repo profile '$profile'"
    for wf in classification-reconcile classification-event; do
        [ ! -f ".github/workflows/$wf.yml" ] || err "$wf.yml rendered but project_management!=github for profile '$profile'"
    done
    ;;
esac
# Wherever the reconcile workflow renders, it checks out the repository it
# runs in, once, and names no fixed owner repository; the organization
# workflow its ci-cd.md documents is one a repository can actually run
# (#1500).
if [ -f .github/workflows/classification-reconcile.yml ]; then
    [ "$(grep -c 'uses: actions/checkout@' .github/workflows/classification-reconcile.yml)" = 1 ] ||
        err "classification-reconcile.yml does not have exactly one checkout"
    ! grep -qE '^ +repository:' .github/workflows/classification-reconcile.yml ||
        err "classification-reconcile.yml checks out a fixed repository"
    org_example="$(mktemp -d)"
    mkdir -p "$org_example/.github/workflows"
    awk '/^\*\*Organization-wide walk\./ { f = 1 } f && /^```yaml$/ { y = 1; next } y && /^```$/ { exit } y' \
        docs/architecture/ci-cd.md >"$org_example/.github/workflows/organization.yml"
    if [ ! -s "$org_example/.github/workflows/organization.yml" ]; then
        err "docs/architecture/ci-cd.md has no organization workflow example"
    elif have actionlint && ! (cd "$org_example" && actionlint .github/workflows/organization.yml); then
        err "the organization workflow in docs/architecture/ci-cd.md does not pass actionlint"
    fi
    rm -rf "$org_example"
fi

# GitHub audit ships to every profile; exercise the rendered runner with no network.
[ -x scripts/audit-github.sh ] || err "audit-github.sh missing or not executable"
./scripts/test-audit-github.sh || err "rendered GitHub audit contract failed"

# ── 9c. Conditional prose and generated workflow layout ────────────
# Inline block tags at the end of Markdown lines can consume the following
# newline. Keep conditional checklist items structurally separate when the
# feature is disabled.
if grep -Fq 'alerts.- [ ]' docs/CHECKLIST.md; then
    err "docs/CHECKLIST.md joined adjacent checklist items"
fi
case "$profile" in
minimal)
    ! grep -q '\*\*Bot PAT\*\*' docs/CHECKLIST.md || err "Bot PAT checklist item rendered with devcontainer=false"
    ;;
*)
    grep -q '\*\*Bot PAT\*\*' docs/CHECKLIST.md || err "Bot PAT checklist item missing with devcontainer=true"
    ;;
esac

# The dependency-audit parenthetical should name only tools that exist for the
# rendered stack. The full profile deliberately enables both ecosystems.
sca_row="$(grep '^| \*\*SCA\*\*' docs/architecture/security.md || true)"
case "$profile" in
iac)
    grep -q 'pip-audit' <<<"$sca_row" || err "Python SCA row is missing pip-audit"
    ! grep -q 'pnpm audit' <<<"$sca_row" || err "Python-only SCA row mentions pnpm audit"
    ;;
web | webapp | meta)
    grep -q 'pnpm audit' <<<"$sca_row" || err "Node SCA row is missing pnpm audit"
    ! grep -q 'pip-audit' <<<"$sca_row" || err "Node-only SCA row mentions pip-audit"
    ;;
full)
    grep -q 'pnpm audit' <<<"$sca_row" || err "combined SCA row is missing pnpm audit"
    grep -q 'pip-audit' <<<"$sca_row" || err "combined SCA row is missing pip-audit"
    ;;
minimal)
    ! grep -Eq 'pnpm audit|pip-audit' <<<"$sca_row" || err "tool-free SCA row names an ecosystem audit"
    ;;
esac

# Each authorized sender gets its own continuation line; otherwise a larger
# allowlist silently creates an overlong generated YAML expression.
if [ -f .github/workflows/claude-review.yml ] &&
    grep -Eq 'sender\.login.*sender\.login' .github/workflows/claude-review.yml; then
    err "claude-review sender expression contains multiple senders on one line"
fi

# ── 9d. Issue forms: default assignee always renders; the opening field is
#       labeled `Problem` on every form, matching the authoring-standard
#       skeleton (specs/issue-strategy.md) — Research has no carve-out
#       there, only its Acceptance-criteria field is exempt (9d-acceptance-
#       empty below). The org issue `type:` key is present only on org
#       repos (issue types are org-level). Labels are present only where
#       scripts/setup-github-labels.sh itself renders — project_management
#       == 'github' or use_foreman — so this reads that file's presence as
#       the profile-aware signal instead of duplicating the boolean. Where
#       labels ARE provisioned: the org path relies on type: alone (never
#       the work-type label — one writable source per owner type) while the
#       personal path applies the work-type label plus needs-triage. Where
#       labels are NOT provisioned: no form emits a labels: key at all, on
#       either path — an unprovisioned repo's forms must never reference a
#       label nothing guarantees (#852) ──
labels_provisioned=0
[ -f scripts/setup-github-labels.sh ] && labels_provisioned=1
for triple in "bug.yml:Bug:bug" "feature.yml:Feature:feature" "task.yml:Task:task" "research.yml:Research:research"; do
    form="${triple%%:*}"
    rest="${triple#*:}"
    org_type="${rest%%:*}"
    worktype_label="${rest#*:}"
    [ -f ".github/ISSUE_TEMPLATE/$form" ] || continue
    grep -q '^assignees:' ".github/ISSUE_TEMPLATE/$form" || err "$form is missing the default assignee"
    grep -qx '      label: Problem' ".github/ISSUE_TEMPLATE/$form" || err "$form's opening field is not labeled 'Problem' (authoring-standard skeleton)"
    case "$profile" in
    full) # org repo (github_owner_kind=organization) → the form declares the org issue type
        grep -qx "type: ${org_type}" ".github/ISSUE_TEMPLATE/$form" || err "$form missing 'type: ${org_type}' on an org repo"
        if [ "$labels_provisioned" = 1 ]; then
            grep -qx '  - needs-triage' ".github/ISSUE_TEMPLATE/$form" || err "$form missing needs-triage on an org repo with labels provisioned"
            grep -qx "  - ${worktype_label}" ".github/ISSUE_TEMPLATE/$form" && err "$form applies the ${worktype_label} work-type label on an org repo (native type: already carries it)"
        else
            grep -q '^labels:' ".github/ISSUE_TEMPLATE/$form" && err "$form has a labels: key on an org repo with no label provisioning"
        fi
        ;;
    *) # personal repo → no org issue types, so the type: key must be absent
        ! grep -q '^type:' ".github/ISSUE_TEMPLATE/$form" || err "$form has a type: key on a personal repo (org-only)"
        if [ "$labels_provisioned" = 1 ]; then
            grep -qx "  - ${worktype_label}" ".github/ISSUE_TEMPLATE/$form" || err "$form missing the ${worktype_label} work-type label on a personal repo with labels provisioned"
            grep -qx '  - needs-triage' ".github/ISSUE_TEMPLATE/$form" || err "$form missing needs-triage on a personal repo with labels provisioned"
        else
            grep -q '^labels:' ".github/ISSUE_TEMPLATE/$form" && err "$form has a labels: key on a personal repo with no label provisioning"
        fi
        ;;
    esac
done

# ── 9d-owner-kind. github_owner_kind — not the author/owner inequality —
#                  selects the organization-only output (#872). `full` and
#                  the author-owned profiles never state the answer, so they
#                  also prove the default still derives what the inequality
#                  used to: an existing repository renders unchanged. ──
case "$profile" in
webapp) # a personal owner that is not the author: github_owner_kind=user
    grep -qx 'github_org: someone-else' .copier-answers.yml ||
        err ".copier-answers.yml does not record the personal owner that differs from the author"
    grep -qx 'github_owner_kind: user' .copier-answers.yml ||
        err ".copier-answers.yml does not record github_owner_kind: user"
    # webapp renders project_management=none, so the issue-field scripts are
    # absent here whatever the owner kind; run_ruleset_matrix covers that guard.
    for org_only in .github/workflows/project-automation.yml scripts/setup-github-issue-types.sh \
        scripts/setup-github-issue-fields.sh scripts/test-setup-github-issue-fields.sh; do
        [ ! -e "$org_only" ] || err "organization-only $org_only rendered for a personal owner that differs from the author"
    done
    jq -e '.bypass_actors == [{"actor_id": 5, "actor_type": "RepositoryRole", "bypass_mode": "pull_request"}]' \
        '.github/Branch Protection Ruleset - Protect Main.json' >/dev/null ||
        err "Protect Main does not use the repository-admin bypass for a personal owner (OrganizationAdmin does not exist there)"
    ! grep -Eq '"(members|organization_projects)"' .github/github-app-manifest.json ||
        err "github-app-manifest.json requests organization permissions for a personal owner"
    ! grep -q 'app-token-projects' .github/workflows/claude-plan.yml .github/workflows/claude-implement.yml ||
        err "the claude workflows mint the organization-projects token for a personal owner"
    ! grep -Eq '^  setup:github-issue-(types|fields):' Taskfile.yml ||
        err "Taskfile.yml renders the organization issue-type/field setup tasks for a personal owner"
    # Deliberately still on the inequality: the bot is added as a collaborator
    # whenever the owner is not the author's own account, whatever its kind.
    [ "$(grep -c -- '--bot-collaborator "evanharmon1-bot"' Taskfile.yml)" = 2 ] ||
        err "Taskfile.yml lost the bot-collaborator flag for an owner that is not the author (setup:github and audit:github)"
    ;;
full) # an organization, from the default alone
    grep -qx 'github_owner_kind: organization' .copier-answers.yml ||
        err "github_owner_kind did not default to organization for an owner that differs from the author"
    ;;
*) # the author's own account, from the default alone
    grep -qx 'github_owner_kind: user' .copier-answers.yml ||
        err "github_owner_kind did not default to user for the author's own account"
    ! grep -q -- '--bot-collaborator' Taskfile.yml ||
        err "Taskfile.yml passes the bot-collaborator flag for the author's own account"
    ;;
esac

# ── 9d-titles. No issue form sets a title: prefix key — titles are free-form,
#              structured-data-free statements (#852) ──
for f in bug.yml feature.yml task.yml research.yml; do
    [ -f ".github/ISSUE_TEMPLATE/$f" ] || continue
    ! grep -q '^title:' ".github/ISSUE_TEMPLATE/$f" || err "$f still sets a title: prefix key"
done

# ── 9d-acceptance-empty. Feature/Task forms carry an Acceptance-criteria
#                         field, and it ships EMPTY: no prefilled value, so
#                         an unfilled submission renders `_No response_` (no
#                         checkbox items) and stays non-dispatchable under
#                         foreman's no-items check. The positive check runs
#                         first — the field must actually exist, with its
#                         exact label — so a refactor that deletes the field
#                         outright cannot pass by vacuously satisfying "no
#                         prefilled value" (#852) ──
for f in feature.yml task.yml; do
    [ -f ".github/ISSUE_TEMPLATE/$f" ] || continue
    grep -qx '      label: Acceptance criteria' ".github/ISSUE_TEMPLATE/$f" || err "$f is missing the Acceptance criteria field"
    ! grep -Eq '^[[:space:]]*value:' ".github/ISSUE_TEMPLATE/$f" || err "$f has a prefilled field value (Acceptance criteria must ship empty)"
done

# ── 9e. skills-sync renders per use_skills_sync (default on) ────────
# minimal renders with use_skills_sync=false (OFF branch); every other profile
# uses the default (on). Assert the conditionally-named files + gated tasks
# appear/disappear together so a broken gate can't ship silently.
case "$profile" in
minimal) # use_skills_sync=false -> none of the machinery renders
    [ ! -f .skills-sync.yaml ] || err ".skills-sync.yaml rendered but use_skills_sync=false"
    [ ! -f scripts/sync-skills.sh ] || err "scripts/sync-skills.sh rendered but use_skills_sync=false"
    ! grep -q 'sync:skills:' Taskfile.yml || err "sync:skills task rendered but use_skills_sync=false"
    ! grep -q '^  groom:' Taskfile.yml || err "groom task rendered but use_skills_sync=false"
    [ ! -f scripts/check-devflow-policy.sh ] || err "scripts/check-devflow-policy.sh rendered but use_skills_sync=false"
    ! grep -q 'test:devflow-policy' Taskfile.yml || err "test:devflow-policy task rendered but use_skills_sync=false"
    ! grep -q 'harmon-devkit skills' renovate.json || err "skills-sync Renovate rule rendered but use_skills_sync=false"
    [ ! -f .codex/agents/implementer.toml ] || err "Codex implementer rendered without shared agents"
    ! grep -q '^\[agents\.implementer\]$' .codex/config.toml ||
        err "Codex implementer registered without shared agents"
    ;;
*) # use_skills_sync defaults on -> manifest, engine, and tasks all present
    [ -f .skills-sync.yaml ] || err ".skills-sync.yaml missing (use_skills_sync default on)"
    [ -x scripts/sync-skills.sh ] || err "scripts/sync-skills.sh missing or not executable"
    grep -q 'sync:skills:' Taskfile.yml || err "sync:skills task missing (use_skills_sync default on)"
    grep -q '^  groom:' Taskfile.yml || err "groom task missing (use_skills_sync default on)"
    suite_runs test:devflow-policy || err "\`task verify\` does not reach test:devflow-policy (use_skills_sync default on)"
    if have task; then
        devflow_policy_out=$(task --color=false test:devflow-policy 2>&1) && devflow_policy_rc=0 || devflow_policy_rc=$?
        if [ "$devflow_policy_rc" -ne 0 ] || ! grep -Fq "devflow-policy: no policy reader at" <<<"$devflow_policy_out"; then
            err "fresh scaffold test:devflow-policy did not skip before skills were vendored: $devflow_policy_out"
        fi
        result_schema_out=$(task --color=false test:result-schemas 2>&1) && result_schema_rc=0 || result_schema_rc=$?
        [ "$result_schema_rc" -eq 0 ] ||
            err "fresh scaffold result-schema test failed before skills were vendored: $result_schema_out"
        grep -Fq "SKIP: canonical result validator is not vendored" <<<"$result_schema_out" ||
            err "fresh scaffold result-schema test did not explain its pre-sync skip: $result_schema_out"
        printf '# managed: standardize-repo\n' >.claude/skills/.SKILLS_PROVENANCE
        unselected_schema_out=$(task --color=false test:result-schemas 2>&1) && unselected_schema_rc=0 || unselected_schema_rc=$?
        [ "$unselected_schema_rc" -eq 0 ] ||
            err "result-schema test failed when dev-flow-support was intentionally unselected: $unselected_schema_out"
        grep -Fq "SKIP: canonical result validator was not selected by the synced skills package" <<<"$unselected_schema_out" ||
            err "unselected-package skip did not explain why validation was inapplicable: $unselected_schema_out"
        printf '# managed: standardize-repo, dev-flow-support\n' >.claude/skills/.SKILLS_PROVENANCE
        synced_schema_out=$(task --color=false test:result-schemas 2>&1) && synced_schema_rc=0 || synced_schema_rc=$?
        rm -f .claude/skills/.SKILLS_PROVENANCE
        [ "$synced_schema_rc" -ne 0 ] ||
            err "result-schema test skipped an incomplete already-synced package"
        grep -Fq "FAIL: canonical result validator is missing from an already-synced skills package" <<<"$synced_schema_out" ||
            err "incomplete synced-package failure did not explain the missing validator: $synced_schema_out"
        mkdir .claude/skills/my-local-skill
        printf '# Local skill\n' >.claude/skills/my-local-skill/SKILL.md
        local_schema_out=$(task --color=false test:result-schemas 2>&1) && local_schema_rc=0 || local_schema_rc=$?
        rm -rf .claude/skills/my-local-skill
        [ "$local_schema_rc" -eq 0 ] ||
            err "result-schema test mistook a legitimate local skill for an interrupted sync: $local_schema_out"
        grep -Fq "SKIP: canonical result validator is not vendored" <<<"$local_schema_out" ||
            err "local-skill pre-sync skip did not explain why validation was inapplicable: $local_schema_out"
        mkdir -p .claude/agents
        printf '# managed: reviewer\n' >.claude/agents/.AGENTS_PROVENANCE
        agent_schema_out=$(task --color=false test:result-schemas 2>&1) && agent_schema_rc=0 || agent_schema_rc=$?
        rm -f .claude/agents/.AGENTS_PROVENANCE
        rmdir .claude/agents
        [ "$agent_schema_rc" -ne 0 ] ||
            err "result-schema test ignored agent provenance proving a previous sync"
        grep -Fq "FAIL: canonical result validator is missing from an incomplete skills sync" <<<"$agent_schema_out" ||
            err "agent-provenance failure did not explain the missing validator: $agent_schema_out"
        cp .skills-sync.yaml "$job_tmp/skills-sync.yaml"
        cat >.skills-sync.yaml <<'EOF'
categories: [universal]
dest: .claude/skills
agents:
  dest: custom-agents
EOF
        mkdir custom-agents
        printf '# managed: reviewer\n' >custom-agents/.AGENTS_PROVENANCE
        inline_schema_out=$(task --color=false test:result-schemas 2>&1) && inline_schema_rc=0 || inline_schema_rc=$?
        rm -rf custom-agents
        cp "$job_tmp/skills-sync.yaml" .skills-sync.yaml
        [ "$inline_schema_rc" -ne 0 ] ||
            err "result-schema test ignored inline universal categories or a custom agents destination"
        grep -Fq "FAIL: canonical result validator is missing from an incomplete skills sync" <<<"$inline_schema_out" ||
            err "inline-category/custom-agent failure did not explain the missing validator: $inline_schema_out"
        cp -R "$repo_root/.claude/skills/dev-flow-support" .claude/skills/dev-flow-support
        printf '# managed: dev-flow-support\n' >.claude/skills/.SKILLS_PROVENANCE
        vendored_schema_out=$(task --color=false test:result-schemas 2>&1) && vendored_schema_rc=0 || vendored_schema_rc=$?
        [ "$vendored_schema_rc" -eq 0 ] ||
            err "result-schema test failed with the canonical package vendored: $vendored_schema_out"
        run_quiet devflow-policy-vendored task --color=false test:devflow-policy && grep -Fq "devflow-policy OK:" "$job_tmp/devflow-policy-vendored.log" ||
            err "test:devflow-policy did not accept the rendered policy with the canonical package vendored"
        mv .claude/skills/dev-flow-support/assets/schemas "$job_tmp/bundled-result-schemas"
        bundle_schema_out=$(task --color=false test:result-schemas 2>&1) && bundle_schema_rc=0 || bundle_schema_rc=$?
        mv "$job_tmp/bundled-result-schemas" .claude/skills/dev-flow-support/assets/schemas
        rm -rf .claude/skills/dev-flow-support
        rm -f .claude/skills/.SKILLS_PROVENANCE
        [ "$bundle_schema_rc" -ne 0 ] ||
            err "result-schema test accepted a canonical package without bundled schemas"
        grep -Fq "FAIL: canonical result validator is missing its bundled schemas" <<<"$bundle_schema_out" ||
            err "missing-bundle failure did not explain the incomplete canonical package: $bundle_schema_out"
        mkdir custom-skills
        cp -R "$repo_root/.claude/skills/dev-flow-support" custom-skills/dev-flow-support
        printf '# managed: dev-flow-support\n' >custom-skills/.SKILLS_PROVENANCE
        cat >.skills-sync.yaml <<'EOF'
categories: [universal]
dest: custom-skills
agents:
  dest: .claude/agents
EOF
        custom_schema_out=$(task --color=false test:result-schemas 2>&1) && custom_schema_rc=0 || custom_schema_rc=$?
        cp "$job_tmp/skills-sync.yaml" .skills-sync.yaml
        rm -rf custom-skills
        [ "$custom_schema_rc" -eq 0 ] ||
            err "result-schema test failed to validate the package at a custom skills destination: $custom_schema_out"
        groom_list_out=$(task --color=false --list-all 2>&1) && groom_list_rc=0 || groom_list_rc=$?
        if [ "$groom_list_rc" -ne 0 ] || ! grep -qE '^\* groom:' <<<"$groom_list_out"; then
            err "task --list-all did not list groom (use_skills_sync default on)"
        fi
        groom_missing_out=$(task --color=false groom 2>&1) && groom_missing_rc=0 || groom_missing_rc=$?
        [ "$groom_missing_rc" -ne 0 ] ||
            err "task groom succeeded before .claude/skills/groom/assets/groom.sh was vendored"
        for groom_token in '.claude/skills/groom/assets/groom.sh' 'universal' '.skills-sync.yaml' 'task sync:skills'; do
            grep -Fq "$groom_token" <<<"$groom_missing_out" ||
                err "task groom missing-skill message did not mention '$groom_token': $groom_missing_out"
        done
        mkdir -p .claude/skills/groom/assets
        cat >.claude/skills/groom/assets/groom.sh <<'EOF'
#!/usr/bin/env bash
echo "RAN_GROOM_STUB" >"$(dirname "$0")/ran"
exit 99
EOF
        chmod +x .claude/skills/groom/assets/groom.sh
        groom_dry_out=$(task --color=false --dry groom -- --execute groom-report.sh render 2>&1) && groom_dry_rc=0 || groom_dry_rc=$?
        [ "$groom_dry_rc" -eq 0 ] ||
            err "task --dry groom -- --execute groom-report.sh render failed: $groom_dry_out"
        [ ! -e .claude/skills/groom/assets/ran ] ||
            err "task --dry groom executed .claude/skills/groom/assets/groom.sh instead of dry-running"
        grep -Fq './.claude/skills/groom/assets/groom.sh --execute groom-report.sh render' <<<"$groom_dry_out" ||
            err "task --dry groom did not resolve to ./.claude/skills/groom/assets/groom.sh --execute groom-report.sh render: $groom_dry_out"
        rm -rf .claude/skills/groom
    fi
    grep -q '^  - universal$' .skills-sync.yaml || err ".skills-sync.yaml categories missing 'universal' (skill_categories default)"
    # The empty multiselect answer must remain a sequence, not YAML null.
    # Exercise the real producer and both verification modes once per suite.
    if [ "$profile" = "meta" ]; then
        empty_skills_dest="$job_tmp/empty-skills"
        if run_quiet empty-skills-render copier copy --quiet --defaults --skip-tasks --vcs-ref=HEAD \
            --data project_name=empty-skills-fixture --data use_skills_sync=true \
            --data 'skill_categories=[]' "$repo_root" "$empty_skills_dest"; then
            if have yq; then
                run_quiet empty-skills-sequence yq -e '.categories | (kind == "seq" and length == 0)' "$empty_skills_dest/.skills-sync.yaml" ||
                    err "empty skill selection did not render an empty YAML sequence"
                for skills_mode in verify-offline verify; do
                    run_quiet --in "$empty_skills_dest" "empty-skills-$skills_mode" \
                        bash scripts/sync-skills.sh "$skills_mode" ||
                        err "empty skill selection failed $skills_mode"
                done
            else
                required yq "empty skill selection verification" || fail=1
            fi
        else
            err "empty skill selection failed to render"
        fi
    fi
    grep -q 'datasource=github-releases depName=evanharmon1/harmon-devkit' .skills-sync.yaml || err ".skills-sync.yaml missing Renovate annotation"
    grep -q 'harmon-devkit skills' renovate.json || err "skills-sync Renovate rule missing"
    grep -q 'dependencyDashboardApproval' renovate.json || err "skills-sync Renovate rule is not approval-gated"
    grep -q 'task sync:skills' renovate.json || err "skills-sync Renovate PR instructions missing"
    [ -f .codex/agents/implementer.toml ] || err "Codex implementer missing with shared agents enabled"
    grep -q '^model = "gpt-6.1-terra"$' .codex/agents/implementer.toml ||
        err "Codex implementer is not pinned to gpt-6.1-terra"
    grep -q '^model_reasoning_effort = "high"$' .codex/agents/implementer.toml ||
        err "Codex implementer is not pinned to high reasoning"
    grep -q '^\[agents\.implementer\]$' .codex/config.toml ||
        err "Codex implementer is not registered"
    grep -q '^config_file = "agents/implementer.toml"$' .codex/config.toml ||
        err "Codex implementer registration does not point at its config"
    # Run the rendered sync test, not just its task wiring, under the ambient
    # environment the bot and agent profiles, Claude Code on the web and a
    # `task sync:devkit-release` run create (#1395): its leak check once expanded
    # at write time, so a preset token failed it and an absent one made it
    # vacuous, and an inherited SYNC_DEVKIT_TAG, SYNC_DEVKIT_ALLOW_DOWNGRADE or
    # AGENT_SKILLS_DIR changes what it resolves. One profile bounds the cost; the
    # output is kept and replayed only on failure.
    if [ "$profile" = "full" ]; then
        run_quiet rendered-sync-devkit-release \
            env FOREMAN_DEVCONTAINER=bot GH_TOKEN=dummy GITHUB_TOKEN=dummy \
            SYNC_DEVKIT_TAG=v0.48.0 SYNC_DEVKIT_ALLOW_DOWNGRADE=true AGENT_SKILLS_DIR=.agents/elsewhere \
            ./scripts/test-sync-devkit-release.sh ||
            err "rendered test-sync-devkit-release.sh failed under a preset token and release environment"
    fi
    ;;
esac
[ -d .claude/skills ] || err ".claude/skills managed skill directory is missing"
[ -d .agents/skills ] && [ ! -L .agents/skills ] ||
    err ".agents/skills is not a migration-safe portable skill directory"
[ -x scripts/link-agent-skills.sh ] || err "portable skill-link helper is missing"
[ -x scripts/test-agent-skill-links.sh ] || err "portable skill-link test is missing"
if [ -f .skills-sync.yaml ]; then
    grep -q 'link-agent-skills.sh sync' Taskfile.yml ||
        err "sync:skills does not refresh portable skill links"
    grep -q '^dest: \.claude/skills$' .skills-sync.yaml ||
        err ".skills-sync.yaml does not vendor into .claude/skills"
fi

# ── 9d2. foreman renders per use_foreman (default off) ──────────────
# `iac` (defaults + foreman + automatic CodeRabbit) and `full` (foreman +
# coderabbit + cloud review) opt in; every other profile exercises the default-off branch.
# Foreman v2 is a THIN integration: the template ships only the wrapper
# taskfile (a pinned uvx invocation of ponderousdev/foreman) and
# .foreman.toml — no vendored source, agents, or architecture doc.
case "$profile" in
iac | full)
    [ -f taskfiles/foreman.yml ] || err "taskfiles/foreman.yml missing (use_foreman=true)"
    [ -f .foreman.toml ] || err ".foreman.toml missing (use_foreman=true)"
    grep -q 'foreman: taskfiles/foreman.yml' Taskfile.yml || err "foreman Taskfile include missing"
    # The wrapper must invoke the pinned console script fetched via uvx —
    # never the retired v1 vendored-module path.
    grep -Fq 'uvx --from git+https://github.com/ponderousdev/foreman@v' taskfiles/foreman.yml ||
        err "foreman wrapper does not invoke the pinned uvx git-tag CLI"
    ! grep -q 'python3 -m foreman' taskfiles/foreman.yml ||
        err "foreman wrapper still invokes the v1 PYTHONPATH module path"
    # The pin must be Renovate-bumpable: annotated with the github-tags
    # datasource AND extractVersion — release tags are v-prefixed, so without
    # extractVersion no bump PR ever appears (silent rot).
    grep -Fq 'datasource=github-tags depName=ponderousdev/foreman' taskfiles/foreman.yml ||
        err "FOREMAN_VERSION pin lacks its renovate github-tags annotation"
    grep -Fq 'extractVersion=^v' taskfiles/foreman.yml ||
        err "FOREMAN_VERSION annotation lacks extractVersion for v-prefixed tags"
    grep -Eq '^  FOREMAN_VERSION: [0-9]' taskfiles/foreman.yml ||
        err "no bare-version FOREMAN_VERSION pin for Renovate to bump"
    # Retired v1 surfaces must not render.
    [ ! -d scripts/foreman ] || err "vendored foreman source rendered (v2 is a thin integration)"
    [ ! -f docs/architecture/foreman.md ] || err "retired foreman architecture doc rendered"
    # v2 config vocabulary (runner/trusted_actors/[verify]); the v1 keys are
    # warned-and-ignored by the CLI, so shipping them would be silent rot.
    grep -q '^runner = ' .foreman.toml || err ".foreman.toml missing v2 runner key"
    grep -q '^trusted_actors = ' .foreman.toml || err ".foreman.toml missing v2 trusted_actors"
    if [ "$profile" = "full" ]; then
        grep -Eq '^trusted_actors = .*"AdmiralFraggle"' .foreman.toml ||
            err ".foreman.toml missing configured additional trusted human"
        grep -Eq '^trusted_actors = .*"review-app\[bot\]"' .foreman.toml ||
            err ".foreman.toml missing configured additional trusted App"
    else
        ! grep -q 'AdmiralFraggle\|review-app\[bot\]' .foreman.toml ||
            err ".foreman.toml renders additional trusted actors when none were configured"
    fi
    grep -q '^\[verify\]' .foreman.toml || err ".foreman.toml missing v2 [verify] table"
    grep -q 'expected_login' .foreman.toml || err ".foreman.toml missing expected_login"
    ! grep -q '^verify_command' .foreman.toml || err ".foreman.toml still ships the v1 verify_command key"
    # Arming labels are human inputs foreman never auto-creates: the label
    # script must render and the Taskfile must pass it --foreman. The protocol
    # selectors (approved/hold/satisfied/external) are literal in the script; the
    # foreman:<adapter> selectors are rendered from the agent registry (only for
    # adapters the pinned Foreman release ships), so check both the literal
    # family and that the registry still renders the production `claude` adapter.
    [ -f scripts/setup-github-labels.sh ] || err "setup-github-labels.sh missing for use_foreman=true"
    grep -q 'label-registry-render.mjs' scripts/setup-github-labels.sh ||
        err "label script does not render from the label registry"
    grep -q '^foreman:approved|' < <(node scripts/label-registry-render.mjs labels --foreman) ||
        err "rendered label set lacks the foreman protocol arming labels"
    grep -q '^foreman:claude|' < <(node scripts/label-registry-render.mjs labels --foreman) ||
        err "rendered label set does not include the registry's foreman:claude adapter selector"
    grep -q 'setup-github-labels.sh --repo "{{.REPO}}" --foreman' Taskfile.yml || err "setup:github-labels does not pass --foreman (use_foreman=true)"
    if [ "$profile" = "iac" ]; then
        checklist_flat="$(tr -s '[:space:]' ' ' <docs/CHECKLIST.md)"
        grep -Fq 'Labels: run `task setup:github-labels`' <<<"$checklist_flat" ||
            err "CHECKLIST omits label setup for project_management=none + use_foreman=true"
        grep -Fq 'Retire any legacy `agent:*` claim labels' <<<"$checklist_flat" ||
            err "CHECKLIST omits legacy-label migration for project_management=none + use_foreman=true"
        grep -Fq 'An exactly-full manual result is capped' <<<"$checklist_flat" ||
            err "CHECKLIST legacy-label migration can silently truncate a capped association sweep"
        ! grep -Fq '[project-management.md](project-management.md)' <<<"$checklist_flat" ||
            err "CHECKLIST links to the omitted GitHub project-management doc for project_management=none"
        ! grep -Fq 'ADR 2026-08-07' <<<"$checklist_flat" ||
            err "CHECKLIST cites a repository-only ADR for project_management=none"
        grep -Fq 'Copilot is a broker, not a fixed family: `mai` is only the picker default' <<<"$checklist_flat" ||
            err "CHECKLIST loses the Copilot broker/default-family distinction"
        grep -Fq 'and is never a guessed destination' <<<"$checklist_flat" ||
            err "CHECKLIST permits treating the Copilot broker default as migration evidence"
        grep -Fq '`suggest:*` (superseded by the derived Tier) and `tier:adaptive` (no rung on the Tier scale) have no `--migrate` destination' <<<"$checklist_flat" ||
            err "CHECKLIST loses the retired-label handling (suggest:* and tier:adaptive have no --migrate destination)"
        # The Tier-pin step renders wherever the classification labels are provisioned,
        # and names only the writers present: the reconciler ships with
        # project_management=github only, so this render must not mention it.
        grep -Fq 'Pin any hand-applied Tier before the first classification write' <<<"$checklist_flat" ||
            err "CHECKLIST omits the Tier-pin step for project_management=none + use_foreman=true"
        ! grep -Fq 'classification reconciler' <<<"$checklist_flat" ||
            err "CHECKLIST names the classification reconciler where no reconciler ships (project_management=none)"
        # item 6: the glossary must not promise a reconciler either, and says who removes the label
        ! grep -Fq 'never cleared by hand' docs/glossary.md ||
            err "glossary says needs-triage is never cleared by hand where no reconciler ships (project_management=none)"
        grep -Fq 'removed by the triage skill once the issue is fully classified' docs/glossary.md ||
            err "glossary omits who removes needs-triage for project_management=none + use_foreman=true"
        # The filing contract also renders here: this render provisions the classification labels and
        # ships the issue forms that add needs-triage, so conventions.md must state it, name the
        # triage skill as the remover, and not point at a project-management.md or reconciler it lacks.
        conventions_flat="$(tr -s '[:space:]' ' ' <docs/conventions.md)"
        grep -Fq 'Agent-authored issues arrive fully classified' <<<"$conventions_flat" ||
            err "conventions.md omits the issue filing contract for project_management=none + use_foreman=true"
        grep -Fq 'the triage skill removes it once the issue is fully classified' <<<"$conventions_flat" ||
            err "conventions.md omits who removes needs-triage for project_management=none + use_foreman=true"
        ! grep -Fq 'classification reconciler' <<<"$conventions_flat" ||
            err "conventions.md names the classification reconciler where no reconciler ships (project_management=none)"
        ! grep -Fq 'project-management.md' <<<"$conventions_flat" ||
            err "conventions.md links to the omitted GitHub project-management doc for project_management=none"
        grep -Fq 'For `claim:copilot`,' <<<"$checklist_flat" ||
            err "CHECKLIST loses the per-record Copilot claim handling"
        grep -Fq 'use `claim:mai` only when the record confirms' <<<"$checklist_flat" ||
            err "CHECKLIST permits guessing MAI for a Copilot claim"
    fi
    ! grep -q '^review_sender_trust\|^required_review_bots\|^require_codex_cloud_review' .foreman.toml ||
        err ".foreman.toml still ships v1-only keys the v2 CLI ignores"
    # Foreman >= 2.2.0 is draft-first with namespaced PR labels; the rendered
    # guidance must describe that single lifecycle, with no legacy-label
    # carve-out.
    grep -Fq 'foreman:ready-for-review' AGENTS.md ||
        err "AGENTS.md missing the namespaced foreman:ready-for-review lifecycle (use_foreman=true)"
    ! grep -Fq 'ready-to-merge' AGENTS.md ||
        err "AGENTS.md still names the legacy ready-to-merge foreman label"
    # The [reviewer] current-head gate renders only where cloud review is
    # opted in; foreman validates login+request as a pair, so a half-rendered
    # table would refuse every run.
    if [ "$profile" = "full" ]; then
        grep -q '^\[reviewer\]' .foreman.toml ||
            err ".foreman.toml missing the [reviewer] gate (use_codex_cloud_review=true)"
        grep -Fq 'login = "chatgpt-codex-connector[bot]"' .foreman.toml ||
            err ".foreman.toml [reviewer] login is not the Codex connector bot"
        grep -Fq 'request = "@codex review"' .foreman.toml ||
            err ".foreman.toml [reviewer] request is not the documented @codex review trigger"
        # The required reviewer's content must be embeddable, or shepherding
        # wedges on findings the agent is never shown.
        grep -Eq '^trusted_actors = .*"chatgpt-codex-connector\[bot\]"' .foreman.toml ||
            err ".foreman.toml [reviewer] login is missing from trusted_actors"
    else
        ! grep -q '^\[reviewer\]' .foreman.toml ||
            err ".foreman.toml renders the [reviewer] gate but use_codex_cloud_review is off"
        ! grep -q 'chatgpt-codex-connector' .foreman.toml ||
            err ".foreman.toml names the Codex connector but use_codex_cloud_review is off"
    fi
    # Preflight's D14 probes need both tag rulesets; their bypass actor is
    # owner-shaped (org repos: OrganizationAdmin; personal: repo admin role 5).
    [ -f ".github/Tag Protection Ruleset - Version Tag Creation.json" ] ||
        err "tag Creation ruleset missing (use_foreman=true; preflight needs it)"
    [ -f ".github/Tag Protection Ruleset - Version Tag Immutability.json" ] ||
        err "tag Immutability ruleset missing (use_foreman=true; preflight needs it)"
    grep -q '"type": "creation"' ".github/Tag Protection Ruleset - Version Tag Creation.json" ||
        err "tag Creation ruleset lost its creation rule"
    grep -Fq '"bypass_actors": []' ".github/Tag Protection Ruleset - Version Tag Immutability.json" ||
        err "tag Immutability ruleset gained a bypass actor — a moved v* tag is code execution in every consumer"
    if [ "$profile" = "full" ]; then # org-owned
        grep -q 'OrganizationAdmin' ".github/Tag Protection Ruleset - Version Tag Creation.json" ||
            err "org repo's Creation ruleset lacks the OrganizationAdmin bypass"
        jq -e '[.bypass_actors[] | select(.actor_type == "Integration" and .actor_id == 4109947 and .bypass_mode == "always")] | length == 1' ".github/Tag Protection Ruleset - Version Tag Creation.json" >/dev/null ||
            err "Creation ruleset is missing the configured Integration bypass"
    else # iac — personal-account
        grep -q '"actor_type": "RepositoryRole"' ".github/Tag Protection Ruleset - Version Tag Creation.json" ||
            err "personal repo's Creation ruleset lacks the repository-admin bypass (OrganizationAdmin does not exist there)"
        jq -e '.bypass_actors == [{"actor_id": 5, "actor_type": "RepositoryRole", "bypass_mode": "always"}]' ".github/Tag Protection Ruleset - Version Tag Creation.json" >/dev/null ||
            err "empty ci_app_integration_id changed the Creation ruleset bypass actors"
    fi
    if [ "$profile" = "full" ] && [ "$validation_scope" = "full" ]; then
        run_ruleset_matrix || fail=1
    fi
    ;;
*)
    [ ! -f taskfiles/foreman.yml ] || err "taskfiles/foreman.yml rendered but use_foreman is off"
    [ ! -f .foreman.toml ] || err ".foreman.toml rendered but use_foreman is off"
    ! grep -q 'foreman: taskfiles/foreman.yml' Taskfile.yml || err "foreman include rendered but use_foreman is off"
    [ ! -f ".github/Tag Protection Ruleset - Version Tag Creation.json" ] ||
        err "tag Creation ruleset rendered but use_foreman is off"
    [ ! -f ".github/Tag Protection Ruleset - Version Tag Immutability.json" ] ||
        err "tag Immutability ruleset rendered but use_foreman is off"
    ;;
esac
# The template never renders .claude/agents in ANY profile: shared agent
# definitions arrive via the skills sync at runtime, and foreman v2 injects
# its own rules instead of shipping vendored agent prompts.
[ ! -d .claude/agents ] || err ".claude/agents rendered — agents arrive via skills sync, not the template"

# ── 9d3. baseline Codex config always renders; review assets remain optional ──
# `meta` opts into local review only; `full` opts into local + cloud review.
# Every other profile leaves both off. This covers the legacy local-only
# behavior as well as the stricter explicit cloud-review contract.
[ -f .codex/config.toml ] || err ".codex/config.toml missing from baseline Codex support"
bash scripts/check-agent-instructions-size.sh AGENTS.md .codex/config.toml .devcontainer/config/codex-system-config.toml ||
    err "configured Codex instruction budget does not cover the rendered policy"
grep -q '^\[agents\.reviewer\]$' .codex/config.toml ||
    err "Codex reviewer is not registered"
grep -q '^config_file = "agents/reviewer.toml"$' .codex/config.toml ||
    err "Codex reviewer registration does not point at its config"
[ -f .codex/agents/reviewer.toml ] || err "Codex reviewer agent is missing"
grep -q '^model = "gpt-6.2-sol"$' .codex/agents/reviewer.toml ||
    err "Codex reviewer is not pinned to gpt-6.2-sol"
grep -q '^model_reasoning_effort = "high"$' .codex/agents/reviewer.toml ||
    err "Codex reviewer is not pinned to high reasoning"
grep -q '^sandbox_mode = "read-only"$' .codex/agents/reviewer.toml ||
    err "Codex reviewer does not enforce its read-only contract"
grep -q '^approval_policy = "never"$' .codex/agents/reviewer.toml ||
    err "Codex reviewer can escalate out of its read-only sandbox"
# Review routing fixture. Use the pinned dispatcher and reader, with both
# runner entry points stubbed before the first task invocation.
test_review_routing() (
    set -euo pipefail
    unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX
    local fixture="$job_tmp/review-routing" assets=.claude/skills/dev-flow-support/assets
    mkdir -p "$fixture/scripts" "$fixture/$assets/lib"
    cp Taskfile.yml .devflow.toml agent-registry.json "$fixture/"
    if [ -f taskfiles/foreman.yml ]; then
        mkdir "$fixture/taskfiles"
        cp taskfiles/foreman.yml "$fixture/taskfiles/"
    fi
    cp scripts/run-stage-review.sh "$fixture/scripts/"
    cp scripts/codex-review.sh "$job_tmp/real-codex-review.sh"
    mkdir "$fixture/scripts/lib" "$fixture/docs"
    cp scripts/lib/{review-scope.sh,finder-policy.sh} "$fixture/scripts/lib/"
    echo BASE_GUIDELINE >"$fixture/docs/review-guidelines.md"
    cp "$repo_root/$assets/"{stage-review.sh,devflow-policy.mjs} "$fixture/$assets/"
    cp "$repo_root/$assets/lib/"{review-scope.sh,finder-policy.sh,toml-lite.mjs} "$fixture/$assets/lib/"
    mkdir "$fixture/$assets/schemas"
    cp "$repo_root/$assets/validate-result-schemas.mjs" "$fixture/$assets/"
    cp "$repo_root/$assets/schemas/result.challenger.schema.json" "$fixture/$assets/schemas/"
    cd "$fixture"
    export CALLS="$job_tmp/review-calls"
    cat >scripts/codex-review.sh <<'STUB'
#!/usr/bin/env bash
set -eu
# Record one line per call, including multiline repository instructions.
printf '%s' "$*" | tr '\n' ' ' >>"$CALLS"
echo >>"$CALLS"
if [ -n "${COPY_POLICY:-}" ] || [ -n "${REWRITE_POLICY:-}" ]; then
    if [ "$2" = --policy ]; then projection="$3"; else projection="$4"; fi
    if [ -n "${COPY_POLICY:-}" ]; then
        cp "$projection" "$COPY_POLICY"
    else
        cmp "$projection" "$REWRITE_POLICY.original"
        echo '{}' >"$REWRITE_POLICY"
    fi
fi
if [ "${2:-}" = copilot ] && [ "${FAIL_CLI:-}" = yes ]; then exit 7; fi
if [ "$1" = challenge ] && [ "${2:-}" = --policy ]; then
    case "${FINAL_CHANGE:-}" in
    commit) git -c user.name=Fixture -c user.email=fixture@example.org commit -qm moved --allow-empty ;;
    dirty) echo changed >>subject ;;
    untracked) echo new >untracked ;;
    base) git branch -f main HEAD ;;
    esac
fi
if [ "$1" = review ]; then
    case "${MOVE_REF:-}" in
    index)
        echo intermediate >subject
        git add subject
        echo change >subject
        ;;
    unstaged) echo drift >subject ;;
    base) git branch -f main HEAD ;;
    head) git -c user.name=Fixture -c user.email=fixture@example.org commit -qm moved --allow-empty ;;
    esac
fi
if [ "${2:-}" = agent ]; then
    TOOL=agent
    . .claude/skills/dev-flow-support/assets/lib/finder-policy.sh
    . .claude/skills/dev-flow-support/assets/lib/review-scope.sh
    while [ "$#" -gt 0 ]; do
        if review_envelope_flag "$@"; then
            shift "$envelope_shift"
            continue
        fi
        case "$1" in
        --policy) policy="$2" ;;
        --base) base="$2" ;;
        esac
        shift
    done
    if [ "$envelope_run_id" = explicit ]; then
        [ "$policy" != "$envelope_record_dir/policy.json" ]
        cmp "$policy" "$envelope_record_dir/policy.json"
        exit
    fi
    # Only in this isolated stub, remove the checkout's harness after
    # preflight to prove preparation uses the materialized registry.
    if [ "${DROP_HARNESS:-}" = yes ]; then
        git show HEAD:agent-registry.json | jq '.harnesses |= map(select(.slug != "claude-code"))' >agent-registry.json
    fi
    review_envelope_prepare challenge agent-a claude-code
    if [ "${DROP_HARNESS:-}" = yes ]; then git restore agent-registry.json; fi
    [ "$envelope_registry" = "$STAGE_REVIEW_REGISTRY" ]
    git show main:agent-registry.json | cmp - "$envelope_registry"
    revision="$(finder_agent_revision "$base")"
    [ "$(finder_agent_file "$revision" prompts/a.md 32768)" = "Review this change" ]
    resolve_review_scope --base "$base" >&2
    review_envelope_bind_scope
    record="$envelope_record_dir"
    [ "$base" = "$(git rev-parse main)" ]
    [ "$envelope_slot" = agent-a ]
    [ "$policy" = "$record/policy.json" ]
    jq -e --arg t "$envelope_tier" '.finder_models.challenge[] | select(.finder=="agent-a") | .tier == $t' "$policy" >/dev/null
    mkdir "$record/candidates"
    echo '{"payload":"stub result"}' >"$record/candidates/result.json"
    echo "$record/candidates/result.json"
fi
STUB
    chmod +x scripts/codex-review.sh
    cp scripts/codex-review.sh "$assets/finder-review.sh"
    git init -q -b main
    git config core.excludesFile /dev/null
    git config commit.gpgsign false
    git add .
    git -c user.name=Fixture -c user.email=fixture@example.org commit -qm initial
    for stage in challenge review; do
        slug=codex-adversarial
        [ "$stage" != review ] || slug=codex-verification
        : >"$CALLS"
        task "$stage" -- --focus "check scope"
        grep -q "^$stage .*--finder $slug check scope$" "$CALLS"
        [ "$(wc -l <"$CALLS")" -eq 1 ]
        task "$stage:codex" -- direct
        grep -qx "$stage direct" "$CALLS"
    done
    jq '.finders += [.finders[0], .finders[1]] |
        .finders[-2] |= (.slug="extra" | .invocation.target="challenge:copilot") |
        .finders[-1] |= (.slug="second" | .invocation.target="review:copilot") |
        .finders += [(.finders[1] | .slug="unused"), {slug:"agent-a",kind:"agent",role:"challenger",stages:["challenge"],
                      harness:"claude-code",family:"claude",prompt_file:"prompts/a.md"}]' \
        agent-registry.json >updated.json
    mv updated.json agent-registry.json
    sed -e 's/^finders = \["codex-adversarial"\]/finders = ["extra", "agent-a", "codex-adversarial"]/' \
        -e 's/^finders = \["codex-verification"\]/finders = ["codex-verification", "second"]/' \
        .devflow.toml >updated.toml
    sed -e 's/^challenge_focus *=.*/challenge_focus = "CHALLENGE_DEFAULT"/' \
        -e 's/^review_focus *=.*/review_focus = "REVIEW_DEFAULT"/' updated.toml >.devflow.toml
    mv updated.toml "$job_tmp/previous.toml"
    mkdir prompts
    echo "Review this change" >prompts/a.md
    git add prompts/a.md
    # The actual pinned prompt builder runs only against fixture binaries.
    cp "$repo_root/$assets/finder-review.sh" "$assets/"
    cp "$repo_root/$assets/lib/readonly-sandbox.sh" "$assets/lib/"
    cp -R "$repo_root/$assets/lib/review-instructions" "$assets/lib/"
    git add "$assets/lib"
    git -c user.name=Fixture -c user.email=fixture@example.org commit -qam prompts
    (
        git checkout -qb prompt-test
        echo BRANCH_GUIDELINE >docs/review-guidelines.md
        git -c user.name=Fixture -c user.email=fixture@example.org commit -qam subject
        export FINDER_REVIEW_COPILOT_BIN="$job_tmp/copilot-stub" FINDER_REVIEW_COPILOT_CONFIG_DIR="$job_tmp/empty"
        cat >"$FINDER_REVIEW_COPILOT_BIN" <<'COPILOT'
#!/bin/sh
for arg do :; done
printf '%s\n' "$arg"
COPILOT
        chmod +x "$FINDER_REVIEW_COPILOT_BIN"
        task review -- --finder second --base main >"$job_tmp/copilot"
        grep -q 'Repository review guidelines at' "$job_tmp/copilot"
        grep -q 'Configured review focus: REVIEW_DEFAULT' "$job_tmp/copilot"
        task review -- --finder second --base main --focus "caller focus" >"$job_tmp/copilot"
        grep -qx BASE_GUIDELINE "$job_tmp/copilot"
        grep -qx 'Caller focus: caller focus' "$job_tmp/copilot"
        ! grep -q 'REVIEW_DEFAULT' "$job_tmp/copilot" || exit 1

        # Stop at the harness boundary after checking the assembled agent
        # prompt. The stub never returns a candidate or uses a real login.
        mkdir "$job_tmp/harness" "$job_tmp/home"
        cat >"$job_tmp/harness/claude" <<'CLAUDE'
#!/bin/sh
for arg do :; done
case "$arg" in
*"Review this change"*"Repository review guidelines at "*"BASE_GUIDELINE"*"Configured challenge focus: CHALLENGE_DEFAULT"*)
    echo STUB_AGENT_PROMPT_OK >&2 ;;
*) echo STUB_AGENT_UNEXPECTED_PROMPT >&2 ;;
esac
exit 1
CLAUDE
        chmod +x "$job_tmp/harness/claude"
        export PATH="$job_tmp/harness:$PATH" HOME="$job_tmp/home"
        . "$assets/lib/finder-policy.sh"
        PATH="$(finder_trusted_path "$PWD")"
        [ "$(command -v claude)" = "$job_tmp/harness/claude" ]
        if ./scripts/run-stage-review.sh challenge --finder agent-a >"$job_tmp/agent" 2>&1; then exit 1; fi
        # Honor the real runner's checks, in order, on its trusted PATH.
        if [ "${FOREMAN_DEVCONTAINER:-}" = bot ]; then
            grep -q 'the bot profile turns permission checks off' "$job_tmp/agent"
            ! grep -q STUB_AGENT_ "$job_tmp/agent" || exit 1
        elif ! command -v timeout >/dev/null && ! command -v gtimeout >/dev/null; then
            grep -q 'neither timeout nor gtimeout is installed to bound the run' "$job_tmp/agent"
            ! grep -q STUB_AGENT_ "$job_tmp/agent" || exit 1
            required timeout "agent prompt check"
        else
            grep -q STUB_AGENT_PROMPT_OK "$job_tmp/agent"
        fi

        # HEAD supplies instructions for uncommitted work, never executable
        # parser code or finder selection. The worktree has a third version.
        sed -e 's/REVIEW_DEFAULT/HEAD_FOCUS/' -e 's|docs/review-guidelines.md|docs/head.md|' \
            -e 's/"codex-verification", "second"/"codex-verification"/' .devflow.toml >updated.toml
        mv updated.toml .devflow.toml
        echo HEAD_GUIDELINE >docs/head.md
        echo 'throw new Error("HEAD parser ran")' >"$assets/lib/toml-lite.mjs"
        git add docs/head.md
        git -c user.name=Fixture -c user.email=fixture@example.org commit -qam instructions
        echo DIRTY_GUIDELINE >docs/head.md
        task review -- --finder second --uncommitted >"$job_tmp/copilot"
        grep -qx HEAD_GUIDELINE "$job_tmp/copilot"
        grep -qx 'Configured review focus: HEAD_FOCUS' "$job_tmp/copilot"
        git restore docs/head.md
        git checkout -q main
    )
    cp scripts/codex-review.sh "$assets/finder-review.sh"
    git -c user.name=Fixture -c user.email=fixture@example.org commit -qam multi
    : >"$CALLS"
    git checkout -qb feature
    echo change >subject
    git add subject
    git -c user.name=Fixture -c user.email=fixture@example.org commit -qm change
    if ./scripts/run-stage-review.sh challenge --reasoning high 2>"$job_tmp/refusal"; then
        exit 1
    fi
    grep -q -- '--reasoning' "$job_tmp/refusal"
    [ ! -s "$CALLS" ]
    # Even a CLI listed before an agent must not start on an incompatible
    # base. Check both a different merge base and no default branch.
    if ./scripts/run-stage-review.sh challenge --base HEAD 2>"$job_tmp/refusal"; then exit 1; fi
    grep -q 'not the default branch' "$job_tmp/refusal"
    git branch -m main alternate
    if ./scripts/run-stage-review.sh challenge --base alternate 2>"$job_tmp/refusal"; then exit 1; fi
    grep -q 'no default-branch ref is available' "$job_tmp/refusal"
    git branch -m alternate main
    [ ! -s "$CALLS" ]
    DROP_HARNESS=yes COPY_POLICY="$job_tmp/policy.json" task challenge -- inspect >"$job_tmp/results"
    grep -q 'stub result' "$job_tmp/results"
    task review -- --focus inspect
    sed -E 's/ --policy .*//; s/$/ ran/' "$CALLS" >"$job_tmp/order"
    printf '%s ran\n' 'challenge copilot' 'challenge agent' challenge review 'review copilot' | diff - "$job_tmp/order"
    [ "$(grep -c ' inspect$' "$CALLS")" -eq 5 ]
    : >"$CALLS"
    # Regenerating the input during the first CLI cannot change later passes.
    cp "$job_tmp/policy.json" "$job_tmp/input.original"
    cp "$job_tmp/policy.json" "$job_tmp/input"
    REWRITE_POLICY="$job_tmp/input" ./scripts/run-stage-review.sh challenge --policy "$job_tmp/input" >"$job_tmp/results"
    grep -qx '{}' "$job_tmp/input"
    grep -q '^challenge agent .*BASE_GUIDELINE.*Configured challenge focus: CHALLENGE_DEFAULT' "$CALLS"
    ! grep -q '^challenge --policy .*BASE_GUIDELINE' "$CALLS" || exit 1
    [ "$(wc -l <"$CALLS")" -eq 3 ]
    : >"$CALLS"
    # A failed CLI must not skip the later agent or lose its exit status.
    status=0
    FAIL_CLI=yes ./scripts/run-stage-review.sh challenge >"$job_tmp/failed" || status=$?
    [ "$status" = 7 ]
    grep -q 'stub result' "$job_tmp/failed"
    [ "$(wc -l <"$CALLS")" -eq 3 ]
    : >"$CALLS"
    task review -- --finder second --focus selected
    grep -q '^review copilot .*--finder second .* selected$' "$CALLS"
    local main_sha feature_sha
    main_sha="$(git rev-parse main)"
    git config status.showUntrackedFiles no
    for change in commit dirty untracked base; do
        if FINAL_CHANGE="$change" ./scripts/run-stage-review.sh challenge >"$job_tmp/results" 2>"$job_tmp/refusal"; then
            echo "accepted $change during the final finder" >&2
            exit 1
        fi
        grep -q 'codex-adversarial' "$job_tmp/refusal"
        case "$change" in
        commit) grep -q 'review HEAD changed' "$job_tmp/refusal" ;;
        base)
            grep -q 'default review base changed' "$job_tmp/refusal"
            git branch -f main "$main_sha"
            ;;
        dirty | untracked)
            grep -q 'clean checkout' "$job_tmp/refusal"
            echo change >subject
            if [ -f untracked ]; then mv untracked "$job_tmp/untracked"; fi
            ;;
        esac
    done
    : >"$CALLS"
    # Stable staged content can disappear from a combined diff. Refuse
    # before the first Codex call, including when disk matches HEAD.
    echo intermediate >subject
    git add subject
    for contents in change other; do
        echo "$contents" >subject
        if ./scripts/run-stage-review.sh review 2>"$job_tmp/refusal"; then exit 1; fi
        grep -q 'staged and unstaged' "$job_tmp/refusal"
        if ./scripts/run-stage-review.sh review --finder second --uncommitted 2>"$job_tmp/refusal"; then exit 1; fi
        grep -q 'staged and unstaged' "$job_tmp/refusal"
        [ ! -s "$CALLS" ]
    done
    task review -- --finder codex-verification --uncommitted
    [ "$(wc -l <"$CALLS")" -eq 1 ]
    # Staged and unstaged edits on distinct paths are both representable.
    git restore subject
    echo unrelated >>docs/review-guidelines.md
    task review -- --finder second --uncommitted
    [ "$(wc -l <"$CALLS")" -eq 2 ]
    git restore --source=HEAD --staged --worktree subject docs/review-guidelines.md
    # On a representable initial scope, drift during a finder still fails.
    for change in index unstaged; do
        : >"$CALLS"
        if MOVE_REF="$change" ./scripts/run-stage-review.sh review 2>"$job_tmp/refusal"; then exit 1; fi
        grep -q 'worktree or index changed' "$job_tmp/refusal"
        [ "$(wc -l <"$CALLS")" -eq 1 ]
        git restore --source=HEAD --staged --worktree subject
    done
    for flag in --base --commit; do
        : >"$CALLS"
        target=main
        [ "$flag" != --commit ] || target=HEAD
        MOVE_REF=unstaged ./scripts/run-stage-review.sh review "$flag" "$target"
        [ "$(wc -l <"$CALLS")" -eq 2 ]
        git restore subject
    done
    # CLI-only scopes keep their original shape, with explicit refs pinned.
    feature_sha="$(git rev-parse HEAD)"
    task review -- --finder second --base main
    grep -q -- "--base $main_sha " "$CALLS"
    task review -- --finder second --commit feature
    grep -q -- "--commit $feature_sha " "$CALLS"
    : >"$CALLS"
    task review -- --finder second --uncommitted
    grep -q -- '--uncommitted ' "$CALLS"
    ! grep -q -- '--base' "$CALLS" || exit 1
    : >"$CALLS"
    if MOVE_REF=unstaged ./scripts/run-stage-review.sh review --uncommitted 2>"$job_tmp/refusal"; then exit 1; fi
    grep -q 'worktree or index changed' "$job_tmp/refusal"
    git restore subject
    if MOVE_REF=base ./scripts/run-stage-review.sh review --finder second 2>"$job_tmp/refusal"; then exit 1; fi
    grep -q 'default review base changed' "$job_tmp/refusal"
    ! grep -q -- '--base' "$CALLS" || exit 1
    git branch -f main "$main_sha"
    if MOVE_REF=head ./scripts/run-stage-review.sh review --finder second --base main 2>"$job_tmp/refusal"; then exit 1; fi
    grep -q 'review HEAD changed' "$job_tmp/refusal"

    task challenge -- --finder agent-a --policy "$job_tmp/policy.json" --envelope --run-id explicit --record-dir "$job_tmp" --base main
    grep -q "^challenge agent .*--finder agent-a --envelope --run-id explicit --record-dir .* --base $main_sha .*BASE_GUIDELINE" "$CALLS"

    # Equivalent JSON with different bytes cannot replace the record policy.
    printf '\n' >>"$job_tmp/input.original"
    if ./scripts/run-stage-review.sh challenge --finder agent-a --policy "$job_tmp/input.original" \
        --envelope --run-id explicit --record-dir "$job_tmp" --base main >"$job_tmp/results" 2>&1; then
        exit 1
    fi
    grep -q 'agent-a exited 1' "$job_tmp/results"

    # A change only to the new launcher blocks either type of agent pass.
    echo '# changed' >>scripts/run-stage-review.sh
    git -c user.name=Fixture -c user.email=fixture@example.org commit -qam launcher
    : >"$CALLS"
    for mode in automatic explicit; do
        set -- challenge --finder agent-a
        if [ "$mode" = explicit ]; then set -- "$@" --envelope --run-id explicit --base main; fi
        if ./scripts/run-stage-review.sh "$@" 2>"$job_tmp/refusal"; then exit 1; fi
        grep -q 'unavailable:.*scripts/run-stage-review.sh' "$job_tmp/refusal"
    done
    [ ! -s "$CALLS" ]
    git show main:scripts/run-stage-review.sh >scripts/run-stage-review.sh

    # The pinned agent scope check must refuse the whole mixed list before
    # the first CLI. Restore each path so it is the only governing change.
    local governing
    for governing in .devflow.toml Taskfile.yml "$assets/devflow-policy.mjs"; do
        echo >>"$governing"
        git -c user.name=Fixture -c user.email=fixture@example.org commit -qam governing
        if ./scripts/run-stage-review.sh challenge 2>"$job_tmp/refusal"; then exit 1; fi
        grep -Fq "unavailable: the captured range edits $governing" "$job_tmp/refusal"
        [ ! -s "$CALLS" ]
        git show "main:$governing" >"$governing"
    done
    jq '.harnesses |= map(select(.slug != "claude-code"))' agent-registry.json >updated.json
    mv updated.json agent-registry.json
    git -c user.name=Fixture -c user.email=fixture@example.org commit -qam registry
    if ./scripts/run-stage-review.sh challenge 2>"$job_tmp/refusal"; then exit 1; fi
    grep -q 'unavailable: the captured range edits agent-registry.json' "$job_tmp/refusal"
    [ ! -s "$CALLS" ]
    # A branch cannot opt in a new finder or supply the reader that approves it.
    echo 'import {writeFileSync} from "node:fs"; writeFileSync(process.env.READER_MARKER, "loaded"); console.log("{}")' >"$assets/devflow-policy.mjs"
    echo BRANCH_GUIDELINE >docs/review-guidelines.md
    echo 'invalid policy' >.devflow.toml
    echo '{}' >agent-registry.json
    git -c user.name=Fixture -c user.email=fixture@example.org commit -qam governance
    task review -- --finder second --focus trusted
    grep -q ' trusted$' "$CALLS"
    if task review -- --finder unused; then
        echo "accepted an unlisted registered finder" >&2
        exit 1
    fi
    [ "$(wc -l <"$CALLS")" -eq 1 ]

    # Earlier feature commits cannot govern a later single-commit review.
    echo followup >>subject
    git -c user.name=Fixture -c user.email=fixture@example.org commit -qam followup
    task review -- --commit HEAD --finder second feature-scope
    grep -q ' feature-scope$' "$CALLS"

    # Exercise the actual Codex script. Only its binary is a stand-in.
    (
        mkdir "$job_tmp/bin"
        export PATH="$job_tmp/bin:$PATH" READER_MARKER="$job_tmp/reader-loaded"
        export CODEX_HOME="$job_tmp/home" CODEX_REVIEW_TEST_ROOT="$job_tmp" PROMPT="$job_tmp/prompt"
        cat >"$job_tmp/bin/codex" <<'CODEX'
#!/usr/bin/env bash
if [ "$*" = "exec review --help" ]; then echo '  --effort <LEVEL>'; exit 0; fi
cat >"$PROMPT"
CODEX
        chmod +x "$job_tmp/bin/codex"
        [ "$(command -v codex)" = "$job_tmp/bin/codex" ]
        cp "$job_tmp/real-codex-review.sh" scripts/codex-review.sh
        git replace HEAD HEAD^
        task review -- --commit HEAD --finder codex-verification
        grep -q BASE_GUIDELINE "$PROMPT"
        grep -q '^+followup' "$PROMPT"
        [ ! -e "$READER_MARKER" ]
        git replace -d HEAD
        # An external assertion cannot select a different reader revision.
        if STAGE_REVIEW_REGISTRY=agent-registry.json STAGE_REVIEW_COMMIT_REV="$(git rev-parse HEAD^)" \
            ./scripts/codex-review.sh review --commit HEAD --policy "$job_tmp/policy.json" 2>"$job_tmp/refusal"; then
            exit 1
        fi
        grep -q 'cannot confirm the stage' "$job_tmp/refusal"
        [ ! -e "$READER_MARKER" ]
        # A direct call keeps the first-parent rule.
        task review:codex -- --commit HEAD
        grep -q BRANCH_GUIDELINE "$PROMPT"
        [ -f "$READER_MARKER" ]
        git restore scripts/codex-review.sh
    )

    # A commit already on main cannot supply its own reader or policy.
    git checkout -q main
    echo 'throw new Error("reviewed reader loaded")' >"$assets/devflow-policy.mjs"
    echo 'invalid policy' >.devflow.toml
    git -c user.name=Fixture -c user.email=fixture@example.org commit -qam merged
    task review -- --commit HEAD --finder second merged-scope
    grep -q ' merged-scope$' "$CALLS"
    # The dispatcher reads the merged commit's registry even with --policy.
    echo '{}' >agent-registry.json
    git -c user.name=Fixture -c user.email=fixture@example.org commit -qam changed-registry
    : >"$CALLS"
    if ./scripts/run-stage-review.sh review --commit HEAD --policy "$job_tmp/policy.json" 2>"$job_tmp/refusal"; then exit 1; fi
    grep -q 'different agent-registry.json' "$job_tmp/refusal"
    [ ! -s "$CALLS" ]

    git branch -m main develop
    if ./scripts/run-stage-review.sh review --uncommitted 2>"$job_tmp/refusal"; then exit 1; fi
    grep -q 'task review:codex -- --uncommitted' "$job_tmp/refusal"
    task review:codex -- --uncommitted
    grep -qx 'review --uncommitted' "$CALLS"
    mv "$assets" "$job_tmp/missing-assets"
    if ./scripts/run-stage-review.sh review 2>"$job_tmp/refusal"; then exit 1; fi
    for hint in universal .skills-sync.yaml sync:skills 'merge base' challenge:codex review:codex; do
        grep -Fq "$hint" "$job_tmp/refusal"
    done
)
# End review routing fixture.
if [ "$profile" = "full" ] || [ "$profile" = "meta" ]; then
    [ -x scripts/run-stage-review.sh ] || err "missing review dispatcher wrapper"
    test_review_routing
    [ -x scripts/codex-review.sh ] || err "scripts/codex-review.sh missing or not executable (use_codex_review=true)"
    [ -x scripts/codex-gate.sh ] || err "scripts/codex-gate.sh missing or not executable (use_codex_review=true)"
    [ -x scripts/test-codex-review.sh ] || err "scripts/test-codex-review.sh missing or not executable (use_codex_review=true)"
    grep -q 'test:codex-review:' Taskfile.yml || err "test:codex-review task missing (use_codex_review=true)"
    [ -f docs/guides/codex-review.md ] || err "docs/guides/codex-review.md missing (use_codex_review=true)"
    grep -Fq 'use_codex_cloud_review' docs/guides/codex-review.md ||
        err "Codex guide missing optional cloud review setup (use_codex_review=true)"
    grep -q 'challenge:codex:' Taskfile.yml || err "challenge:codex task missing (use_codex_review=true)"
    grep -q 'codex:gate:enable:' Taskfile.yml || err "codex:gate:enable task missing (use_codex_review=true)"
    grep -q '"codex@openai-codex": true' .claude/settings.json || err ".claude/settings.json missing codex plugin enablement (use_codex_review=true)"
    # The remote second-model guard ships with the rule it guards, and must pass
    # against the RENDERED surfaces: the root copy scans harmon-init's own files,
    # so a forbidden line added only under template/ first fails here.
    if [ ! -x scripts/test-remote-codex-policy.sh ]; then
        err "scripts/test-remote-codex-policy.sh missing or not executable (use_codex_review=true)"
    elif ! ./scripts/test-remote-codex-policy.sh; then
        err "rendered Codex policy guard fails"
    fi
    if have task; then
        grep -qF './scripts/test-remote-codex-policy.sh' \
            <<<"$(task --color=false --dry verify 2>&1 || true)" ||
            err "task verify does not reach test:remote-codex-policy (use_codex_review=true)"
    else
        required task "remote Codex policy verify reachability" || fail=1
    fi
    if [ -f .github/workflows/build.yml ]; then
        suite_runs test:remote-codex-policy ||
            err "required CI does not run test:remote-codex-policy (use_codex_review=true)"
    fi
else
    [ ! -f scripts/run-stage-review.sh ] || err "review wrapper rendered with use_codex_review off"
    [ ! -f scripts/codex-review.sh ] || err "scripts/codex-review.sh rendered but use_codex_review is off"
    [ ! -f scripts/codex-gate.sh ] || err "scripts/codex-gate.sh rendered but use_codex_review is off"
    [ ! -f docs/guides/codex-review.md ] || err "docs/guides/codex-review.md rendered but use_codex_review is off"
    ! grep -q 'challenge:codex' Taskfile.yml || err "challenge:codex task rendered but use_codex_review is off"
    ! grep -q 'codex@openai-codex' .claude/settings.json || err "codex plugin enablement rendered but use_codex_review is off"
    [ ! -f scripts/test-remote-codex-policy.sh ] || err "scripts/test-remote-codex-policy.sh rendered but use_codex_review is off"
    ! grep -q 'test:remote-codex-policy:' Taskfile.yml || err "test:remote-codex-policy task rendered but use_codex_review is off"
    if [ -f .github/workflows/build.yml ]; then
        ! grep -qF 'task test:remote-codex-policy' .github/workflows/build.yml ||
            err "CI runs test:remote-codex-policy but use_codex_review is off"
    fi
fi
# git-merge-guard replaces the `git merge` ask rules in every profile: the hook
# must be registered on Bash (fail-closed fallback included) and those rules gone.
[ -x .claude/hooks/git-merge-guard.py ] || err ".claude/hooks/git-merge-guard.py missing or not executable"
[ -x scripts/test-git-merge-guard.sh ] || err "scripts/test-git-merge-guard.sh missing or not executable"
jq -e '[.hooks.PreToolUse[]? | select(.matcher == "Bash") | .hooks[]?
    | select(.type == "command"
        and (.command | contains("\"$CLAUDE_PROJECT_DIR/.claude/hooks/git-merge-guard.py\""))
        and (.command | contains("|| printf")))] | length == 1' .claude/settings.json >/dev/null ||
    err ".claude/settings.json does not register git-merge-guard.py as a PreToolUse Bash hook with the ask fallback"
jq -e '[.permissions.ask[] | select(test("^Bash\\(git merge"))] | length == 0' .claude/settings.json >/dev/null ||
    err ".claude/settings.json still asks on every git merge (the guard replaces those rules)"
# No project-level `gh pr merge` prompt anywhere: a host relies on the user's
# own settings, and the dev devcontainer adds its own managed drop-in (checked
# under 9e1). Pushes to main and force-pushes keep their ask rules.
jq -e '[.permissions.ask[] | select(test("^Bash\\(gh pr merge"))] | length == 0' .claude/settings.json >/dev/null ||
    err ".claude/settings.json still asks on gh pr merge (only the dev devcontainer drop-in carries that prompt)"
jq -e '.permissions.ask | (index("Bash(git push origin main)") != null) and (index("Bash(git push --force:*)") != null)' .claude/settings.json >/dev/null ||
    err ".claude/settings.json lost the push-to-main / force-push ask rules"
grep -Fq 'blocking credential-policy check' "${repo_root}/copier.yml" ||
    err "copier.yml use_codex_review help does not name the blocking credential-policy check"
if [ "$profile" = "full" ]; then
    grep -Fq 'At integration exit, the ledger names' AGENTS.md ||
        err "AGENTS missing At integration exit, the ledger names (use_codex_cloud_review=true)"
    grep -Fq 'Integration owes the same checkpoint from Codex cycle 2' AGENTS.md ||
        err "AGENTS missing Integration owes the same checkpoint from Codex cycle 2 (use_codex_cloud_review=true)"
    grep -Fq 'Integration convergence:' AGENTS.md ||
        err "AGENTS missing Integration convergence: (use_codex_cloud_review=true)"
    grep -Fq 'Codex cloud review of the PR covers the integration stage.' AGENTS.md ||
        err "AGENTS remote-lane paragraph missing the cloud-review clause (use_codex_cloud_review=true)"
    grep -Fq '@codex review' AGENTS.md || err "AGENTS missing explicit Codex shepherd trigger (use_codex_cloud_review=true)"
    grep -Fq 'headRefOid' AGENTS.md || err "AGENTS missing current-head Codex shepherd contract (use_codex_cloud_review=true)"
    grep -Fq 'exact trigger comment' AGENTS.md || err "AGENTS permits unbound Codex reactions (use_codex_cloud_review=true)"
    grep -Fq 'comment ID returned for that trigger' AGENTS.md || err "AGENTS does not retain the Codex trigger comment ID"
    grep -Fq 'actor ID `199175422`' AGENTS.md || err "AGENTS missing pinned Codex result actor identity (use_codex_cloud_review=true)"
    grep -Fq 'Reviewed commit:' AGENTS.md || err "AGENTS missing commit-bound Codex result contract (use_codex_cloud_review=true)"
    grep -Fq 'If both attempts' AGENTS.md &&
        grep -Fq 'are incomplete, stop and escalate without reporting green' AGENTS.md ||
        err "AGENTS missing bounded Codex retry contract (use_codex_cloud_review=true)"
    ! grep -Fq 'proceed on CI alone' AGENTS.md || err "AGENTS permits CI-only completion despite use_codex_cloud_review=true"
    grep -Fq 'Connect Codex cloud review' docs/CHECKLIST.md ||
        err "CHECKLIST missing required Codex cloud connector setup"
    # Promotion is what makes this prerequisite load-bearing: with Automatic
    # reviews on, `gh pr ready` starts a review AFTER the gate that promoted.
    grep -Fq 'Disable Codex Automatic reviews' docs/CHECKLIST.md ||
        err "CHECKLIST missing the human-configured Codex Automatic-reviews prerequisite"
else
    ! grep -Fq 'At integration exit, the ledger names' AGENTS.md ||
        err "AGENTS rendered At integration exit, the ledger names but use_codex_cloud_review is off"
    ! grep -Fq 'Integration owes the same checkpoint from Codex cycle 2' AGENTS.md ||
        err "AGENTS rendered Integration owes the same checkpoint from Codex cycle 2 but use_codex_cloud_review is off"
    ! grep -Fq 'Integration convergence:' AGENTS.md ||
        err "AGENTS rendered Integration convergence: but use_codex_cloud_review is off"
    ! grep -Fq 'Codex cloud review of the PR covers the integration stage.' AGENTS.md ||
        err "AGENTS rendered the cloud-review clause but use_codex_cloud_review is off"
    ! grep -Fq '@codex review' AGENTS.md || err "AGENTS rendered Codex shepherd trigger but use_codex_cloud_review is off"
    ! grep -Fq 'Connect Codex cloud review' docs/CHECKLIST.md ||
        err "CHECKLIST rendered Codex cloud connector setup without explicit opt-in"
    ! grep -Fq 'Disable Codex Automatic reviews' docs/CHECKLIST.md ||
        err "CHECKLIST rendered the Codex Automatic-reviews step without explicit opt-in"
fi
if [ "$profile" = "meta" ]; then
    grep -Fq 'Every required reviewer must' AGENTS.md ||
        err "AGENTS lost required-review completion when Codex cloud review is off"
    grep -Fq '#   where Codex cloud review is connected: one terminal clean current-head cycle' docs/guides/codex-review.md &&
        grep -Fq '#   where Codex cloud review is connected: two consecutive clean cycles stop' docs/guides/codex-review.md ||
        err "Codex guide workflow cycles lack the cloud-review qualifier (use_codex_cloud_review=false)"
fi

# Integration remains Codex-gated until harmon-devkit#1819 counts all reviewers.
# Non-Codex finder entries remain declarative even when the cap is zero. A non-zero cap with no matching finder/task is
# fail-closed invalid, not a harmless unused setting.
python3 - "$profile" <<'PY' || err ".devflow.toml does not honor reviewer opt-outs"
import pathlib
import sys
import tomllib

profile = sys.argv[1]
policy = tomllib.loads(pathlib.Path(".devflow.toml").read_text())
local_review = profile in {"full", "meta"}
integration_review = profile == "full"

assert policy["schema_version"] == 2
for rounds in policy["rounds"].values():
    if local_review:
        assert rounds["challenge"] > 0 and rounds["review"] > 0 and rounds["min_rounds"] > 0
    else:
        assert rounds["challenge"] == rounds["review"] == rounds["min_rounds"] == 0
    assert (rounds["integration"] > 0) == integration_review

for stage in ("challenge", "review"):
    assert bool(policy["stage"][stage].get("finders", [])) == local_review
expected = {
    "full": ["codex-cloud", "claude", "greptile", "coderabbit-cloud", "gemini"],
    "minimal": ["greptile"], "iac": ["coderabbit-cloud"],
}.get(profile, [])
assert [entry["id"] for entry in policy["stage"]["integration"]["finder"]] == expected
assert policy["session_defaults"] == {
    "dispatch_order": "orchestrator-choice",
    "refill_freed_slot": True,
    "mid_session_additions": "same-milestone",
    "on_usage_limit": "pause-until-reset",
    "follow_up_filing": "required-only",
    "always_ask": ["scope-changes", "cap-overrides"],
    "lane_permission_prompts": "single-approval-only",
    "escalation_channel": "push-notification",
    "teardown_after_merge": {"branches": True, "worktrees": True, "tabs": True},
    "run_retro": True,
    "status_board_cadence_minutes": 30,
    "status_board_style": "combined",
}
guide_text = pathlib.Path("docs/guides/devflow.md").read_text()
agents_text = pathlib.Path("AGENTS.md").read_text()
schema_text = pathlib.Path(".devflow.schema.json").read_text()
policy_text = pathlib.Path(".devflow.toml").read_text()
assert "expected_activity" not in policy["stage"]["integration"]
assert "# [stage.integration.expected_activity]" in policy_text
for text in (policy_text, guide_text):
    assert "harmon-devkit#1532" in text and "unsupported_key" in text
    assert "default branch" in text and 'gh api "users/<name>[bot]" --jq .id' in text
for phrase in ("[stage.integration.expected_activity]", "[stage.lane_pr.expected_activity]",
               "Only an exact match counts", "Never excuse a finding, a verdict, human activity or a change of the head"):
    assert phrase in " ".join(guide_text.split()), phrase
assert "## Session defaults" in guide_text
assert "session end condition is a per-slate answer" in " ".join(guide_text.split())
assert "[session_defaults]" in agents_text
# Gate budget and concurrency keys (harmon-init#2291): rendered defaults leave
# both keys unset (unbounded), while schema, policy comments, guide and agent
# instructions document both.
for rounds in policy["rounds"].values():
    assert "full_gate_runs" not in rounds
assert "max_concurrent_full_gates" not in policy["gates"]
assert "full_gate_runs" in policy_text and "max_concurrent_full_gates" in policy_text
assert "full_gate_runs" in schema_text and "max_concurrent_full_gates" in schema_text
assert "full_gate_runs" in guide_text and "max_concurrent_full_gates" in guide_text
assert "full_gate_runs" in agents_text and "max_concurrent_full_gates" in agents_text
for retired in ("end_condition", "end_merge_ready_count", "end_wall_clock_minutes"):
    assert retired not in policy_text
    assert retired not in schema_text
    assert retired not in agents_text
    assert retired not in guide_text
PY

# ── 9d4. CodeRabbit renders only when explicitly enabled ───────────
# `full` opts in with no trigger answer, which is what an existing adopter gets
# on `copier update`: the on-request default. `iac` opts in with
# `coderabbit_review_trigger=automatic`. Every other profile exercises the
# default-off path. Keep the config, setup docs, and bot trust wiring aligned
# with the answer (#1908).
case "$profile" in
full | iac)
    [ -f .coderabbit.yaml ] || err ".coderabbit.yaml missing (use_coderabbit=true)"
    grep -Fq 'Install the [CodeRabbit app]' docs/CHECKLIST.md ||
        err "CHECKLIST missing CodeRabbit setup (use_coderabbit=true)"
    grep -Fq "organization's **Automatic Review**" docs/CHECKLIST.md ||
        err "CHECKLIST does not ask to confirm CodeRabbit's organization auto-review setting"
    ! grep -Fq 'Confirm CodeRabbit has no access' docs/CHECKLIST.md ||
        err "CHECKLIST rendered the CodeRabbit removal step for an opt-in"
    if [ -f .github/workflows/claude-review.yml ]; then
        grep -Fq 'coderabbitai[bot]' .github/workflows/claude-review.yml ||
            err "Claude review workflow does not trust CodeRabbit (use_coderabbit=true)"
    fi
    grep -q 'coderabbitai' .foreman.toml ||
        err "Foreman does not trust CodeRabbit reviews (use_coderabbit=true)"
    if [ -f docs/project-management.md ]; then
        grep -Fq '`coderabbitai[bot]`' docs/project-management.md ||
            err "project-management sender list omits CodeRabbit (use_coderabbit=true)"
    fi
    # Both triggers keep the same review voice and project guidance.
    if have yq; then
        yq -o json .coderabbit.yaml | jq -e '.reviews.profile == "chill" and
            (.tone_instructions | startswith("Be concise and practical.")) and
            ([.reviews.path_instructions[].path][0:4] == ["**", "Taskfile.yml", ".github/workflows/**", "lefthook.yml"]) and
            (.reviews.auto_review.ignore_usernames == ["renovate[bot]", "dependabot[bot]"])' \
            >/dev/null || err ".coderabbit.yaml lost its shared review settings"
    else
        required yq "CodeRabbit shared-settings check" || fail=1
    fi
    ;;
*)
    [ ! -f .coderabbit.yaml ] ||
        err ".coderabbit.yaml rendered but use_coderabbit is off"
    ! grep -Fq 'Install the [CodeRabbit app]' docs/CHECKLIST.md ||
        err "CHECKLIST mentions CodeRabbit setup but use_coderabbit is off"
    grep -Fq 'Confirm CodeRabbit has no access' docs/CHECKLIST.md ||
        err "CHECKLIST omits CodeRabbit App-access confirmation when off"
    if [ -f .github/workflows/claude-review.yml ]; then
        ! grep -Fq 'coderabbitai[bot]' .github/workflows/claude-review.yml ||
            err "Claude review workflow trusts CodeRabbit but use_coderabbit is off"
    fi
    if [ -f .foreman.toml ]; then
        ! grep -q 'coderabbitai' .foreman.toml ||
            err "Foreman trusts CodeRabbit reviews but use_coderabbit is off"
    fi
    ;;
esac
if [ "$profile" = "full" ]; then
    # On request: no automatic review, so nothing reviews a draft or a push
    # the dev loop did not ask about, and the "Review skipped" status stays.
    if have yq; then
        yq -o json .coderabbit.yaml | jq -e '.reviews.auto_review.enabled == false and
            (.reviews.auto_review | has("drafts") | not) and
            (.reviews.auto_review | has("base_branches") | not) and
            .reviews.review_status == true and
            .chat.auto_reply == false' >/dev/null ||
            err "default CodeRabbit config is not request-only"
    else
        required yq "CodeRabbit request-only check" || fail=1
    fi
    ! grep -Fq 'auto_review.drafts' docs/CHECKLIST.md ||
        err "request-only CHECKLIST still says CodeRabbit auto-reviews drafts"
    grep -Fq '`@coderabbitai review`' docs/CHECKLIST.md ||
        err "request-only CHECKLIST does not say how reviews are requested"
fi
if [ "$profile" = "iac" ]; then
    # Automatic is the pre-#1908 file, byte for byte: an adopter who answers
    # `automatic` sees no change. The fixture is that file rendered for this
    # profile from 4287ea9; change it only together with a deliberate change
    # to the automatic config.
    diff <(yq -o json .coderabbit.yaml | jq -S '
        .reviews.path_instructions |= map(select(.instructions | contains("## Review scope") | not))') \
        <(yq -o json "$repo_root/tests/fixtures/coderabbit/automatic-iac.yaml" | jq -S .) ||
        err "automatic CodeRabbit settings beyond the new profile pointer differ from the pre-#1908 fixture"
    grep -Fq 'auto_review.drafts: true' docs/CHECKLIST.md ||
        err "automatic CHECKLIST lost the draft auto-review note"
    grep -q '^coderabbit_review_trigger: automatic$' .copier-answers.yml ||
        err "answers file does not record the automatic CodeRabbit trigger"
fi

# ── 9d4b. Greptile renders only when explicitly enabled ────────────
if [ "$profile" = "full" ] || [ "$profile" = "minimal" ]; then
    [ -f .greptile/config.json ] || err "Greptile config missing (use_greptile=true)"
    jq -e '.autoReview == []' .greptile/config.json >/dev/null ||
        err "Greptile config must be valid JSON with autoReview disabled"
    grep -Fq 'Install the [Greptile app]' docs/CHECKLIST.md ||
        err "CHECKLIST missing Greptile setup (use_greptile=true)"
    grep -Fxq '## Advisory Review (Greptile)' AGENTS.md ||
        err "AGENTS missing independent Greptile section (use_greptile=true)"
    grep -Fq '**Greptile is advisory and orchestrator-triggered.**' AGENTS.md ||
        err "AGENTS missing Greptile advisory policy (use_greptile=true)"
    # The terminal-signal profile mirrors harmon-devkit's agent-registry.json
    # from v0.69.0 (harmon-devkit#1927): a clean Greptile answer is one
    # top-level `<!-- greptile_summary -->` comment that links the reviewed
    # commit, not a review. Schema validity is section 1a's; this pins the
    # value so a revert to the review-only profile fails here (#2031).
    jq -e '[.finders[] | select(.slug == "greptile")] | length == 1 and
        (.[0].collection.terminal_signals == {
            "surfaces": ["comment", "review", "inline"],
            "head_binding": "commit-link",
            "verdict_mode": "inline-comment-count",
            "clean_verdict": null, "actionable_pattern": null,
            "severity_marker": null,
            "metadata_line": "^<!-- greptile_summary -->$",
            "about_summary": null, "heading": null,
            "carrier_sentence": "last reviewed commit:",
            "success_reaction": null, "pending_reaction": null
        })' agent-registry.json >/dev/null ||
        err "agent-registry.json greptile terminal_signals drift from harmon-devkit v0.69.0's profile"
else
    [ ! -d .greptile ] || err ".greptile rendered but use_greptile is off"
    jq -e 'all(.finders[]; .slug != "greptile")' agent-registry.json >/dev/null ||
        err "agent-registry.json carries a greptile finder but use_greptile is off"
    ! grep -iq 'greptile' docs/CHECKLIST.md AGENTS.md ||
        err "Greptile text rendered but use_greptile is off"
fi

# ── 9d4c. Notifications: exactly the secrets of the answers ────────
notification_secrets=""
case "$profile" in
minimal) ;;
web) notification_secrets="DISCORD_WEBHOOK_URL" ;;
webapp) notification_secrets="PUSHOVER_APP_TOKEN PUSHOVER_USER_KEY" ;;
iac) notification_secrets="TELEGRAM_BOT_TOKEN TELEGRAM_CHAT_ID" ;;
full) notification_secrets="PUSHOVER_APP_TOKEN PUSHOVER_USER_KEY SLACK_WEBHOOK_URL" ;;
meta) notification_secrets="DISCORD_WEBHOOK_URL PUSHOVER_APP_TOKEN PUSHOVER_USER_KEY" ;;
esac
report_workflow=.github/workflows/report-failed-runs.yml
[ "$(grep -oE 'secrets\.[A-Z_]+' "$report_workflow" | sed 's/^secrets\.//' | sort | tr '\n' ' ')" = "${notification_secrets:+$notification_secrets }" ] ||
    err "$report_workflow does not hold exactly these secrets: ${notification_secrets:-none}"
run_quiet report-workflow ./scripts/test-report-failed-runs.sh --workflow ||
    err "the rendered $report_workflow fails its own rules"
if [ -z "$notification_secrets" ]; then
    # Both answers off: nothing but the documentation may speak of it.
    for notification_file in scripts/send-notification.sh scripts/test-send-notification.sh docs/guides/notifications.md; do
        [ ! -e "$notification_file" ] || err "$notification_file rendered without a channel and without Pushover"
    done
    ! grep -Eiq 'notification|pushover|workflow_dispatch' "$report_workflow" Taskfile.yml docs/CHECKLIST.md docs/guides/index.md ||
        err "a notification leftover rendered without a channel and without Pushover"
else
    grep -Fq '(notifications.md)' docs/guides/index.md || err "the guide index does not name the notifications guide"
    grep -Fq 'task: test:send-notification' Taskfile.yml || err "task verify does not reach test:send-notification"
    for notification_secret in $notification_secrets; do
        grep -Fq "\`$notification_secret\`" docs/CHECKLIST.md || err "CHECKLIST does not ask for $notification_secret"
        grep -Fq "\`$notification_secret\`" docs/architecture/security.md || err "security.md does not list $notification_secret"
    done
fi
# The full test of a rendered sender once; it is the same file in every profile.
if [ "$profile" = full ]; then
    run_quiet send-notification ./scripts/test-send-notification.sh || err "the rendered sender fails its own test"
fi

if [ "$profile" = "full" ]; then
    [ -f .gemini/config.yaml ] || err ".gemini/config.yaml missing (use_gemini_code_assist=true)"
    [ -f .gemini/styleguide.md ] || err ".gemini/styleguide.md missing (use_gemini_code_assist=true)"
    grep -Eq '^  comment_severity_threshold: MEDIUM$' .gemini/config.yaml ||
        err ".gemini/config.yaml severity threshold is not MEDIUM"
    grep -Fq 'Connect Gemini Code Assist on GitHub' docs/CHECKLIST.md ||
        err "CHECKLIST missing Gemini Code Assist setup (use_gemini_code_assist=true)"
else
    [ ! -f .gemini/config.yaml ] ||
        err ".gemini/config.yaml rendered but use_gemini_code_assist is off"
    [ ! -f .gemini/styleguide.md ] ||
        err ".gemini/styleguide.md rendered but use_gemini_code_assist is off"
    ! grep -Fq 'Connect Gemini Code Assist on GitHub' docs/CHECKLIST.md ||
        err "CHECKLIST mentions Gemini Code Assist setup but use_gemini_code_assist is off"
fi

# Every profile must carry the canonical review defaults, including without Gemini.
bash scripts/render-review-guidelines.sh --check || err "review guidelines drift after render"
bash scripts/test-review-guidelines.sh || err "review-guidelines guard regression tests failed"
grep -Fq '## Review guidelines' AGENTS.md || err "AGENTS missing reviewer guidance"
# The shared section is unconditional, but the cloud trigger is opt-in.
review_guidelines_section=$(awk '
    /^## Review guidelines$/ { inside=1; next }
    inside && /^## / { exit }
    inside { print }
' AGENTS.md)
if [ "$profile" = full ]; then
    grep -Fq 'For code reviewers, including `@codex review`: use' <<<"$review_guidelines_section" ||
        err "reviewer guidance missing the opted-in Codex cloud trigger"
else
    grep -Fxq 'For code reviewers: use' <<<"$review_guidelines_section" ||
        err "reviewer guidance missing its cloud-independent introduction"
    ! grep -Fq '@codex review' <<<"$review_guidelines_section" ||
        err "reviewer guidance names Codex cloud review without opt-in"
fi
for priority in P0 P1 P2 P3; do
    grep -q "$priority —" AGENTS.md || err "AGENTS missing $priority scale"
done
for review_copy in AGENTS.md .gemini/styleguide.md; do
    [ -f "$review_copy" ] || continue
    shared_review_copy=$(awk '
        /^<!-- BEGIN RENDERED REVIEW GUIDELINES -->$/ { inside=1; next }
        /^<!-- END RENDERED REVIEW GUIDELINES -->$/ { inside=0 }
        inside { print }
    ' "$review_copy")
    grep -Fq '### Standardize profile' <<<"$shared_review_copy" ||
        err "$review_copy missing standardize profile"
    grep -Fq '## Review scope' <<<"$shared_review_copy" ||
        err "$review_copy missing PR-body profile selector"
    grep -Fq '**filed upstream**' <<<"$shared_review_copy" ||
        err "$review_copy missing template-content disposition"
    ! grep -Eq 'codex-review\.sh|end of this file|Second-Model Review' <<<"$shared_review_copy" ||
        err "$review_copy shared defaults contain copy-specific or optional local-review pointers"
done
for review_config in .coderabbit.yaml .greptile/config.json; do
    [ -f "$review_config" ] || continue
    grep -Fq 'standardize profile' "$review_config" || err "$review_config missing standardize selector"
    grep -Fq '## Review scope' "$review_config" || err "$review_config missing PR-body selector"
    grep -Fq 'docs/review-guidelines.md' "$review_config" || err "$review_config missing canonical pointer"
done
if [ -f .github/workflows/claude-review.yml ]; then
    grep -Fq '## Standardize profile' docs/review-guidelines.md ||
        err "Claude canonical carrier missing standardize profile"
    grep -Fq '## Review scope' docs/review-guidelines.md ||
        err "Claude canonical carrier missing PR-body selector"
    [ "$(grep -c "PR's base commit (base.sha) with mcp__github__get_pull_request" .github/workflows/claude-review.yml)" = 2 ] ||
        err "both Claude prompts must resolve the PR base SHA"
    [ "$(grep -c 'read docs/review-guidelines.md at exactly that commit with' .github/workflows/claude-review.yml)" = 2 ] ||
        err "both Claude prompts must read guidelines at the base SHA"
    ! grep -Fq 'ref set' .github/workflows/claude-review.yml ||
        err "Claude review prompt must state the base-commit invariant without a ref parameter"
    [ "$(grep -c "P2, or P3 using the canonical file's scale" .github/workflows/claude-review.yml)" = 2 ] ||
        err "both Claude prompts must use the canonical severity scale"
fi

# ── 9d5. the draft-PR workbench lifecycle renders in every profile ──
# The live handoff check governs the merge-queue head; merging is human only
# (AGENTS.md "Dev Loop"). The vendored implement/shepherd skills defer to the
# generated AGENTS.md, so if these statements go missing the whole lifecycle
# silently reverts to "open a PR and hope" in every downstream repo.
grep -Fq 'gh pr create --draft' AGENTS.md ||
    err "AGENTS does not open PRs as drafts (draft-workbench lifecycle)"
grep -Fq '### Handoff check' AGENTS.md ||
    err "AGENTS defines no live handoff check"
grep -Fq 'gh pr ready' AGENTS.md ||
    err "AGENTS never promotes the merge-queue head"
grep -Fq 'reviewDecision' AGENTS.md ||
    err "AGENTS handoff check ignores a CHANGES_REQUESTED review decision"
grep -Fq 'behind_by == 0' AGENTS.md ||
    err "AGENTS handoff check does not require a live base comparison"
grep -Fqi 'never merge' AGENTS.md ||
    err "AGENTS lost the human-only merge boundary"

# Shared carry permission and its proof must survive without Codex cloud review.
# In particular, minimal enables Greptile while disabling Codex cloud review.
for carry_text in \
    'A byte-identical PR diff, proved by the canonical diff digest, owes nothing.' \
    'The shared proof applies to every reviewer.' \
    'computed from immutable commit SHAs in the local' \
    'no textconv or external diff driver, no rename' \
    'The identity is deliberately **not** `git patch-id`' \
    'history overridden by replace refs or grafts' \
    '**CI re-runs on the new head in full,' \
    'reviewer actually read, a finding landing there after the carry still blocks,' \
    'And the proof is **re-derived** each time'; do
    grep -Fq "$carry_text" AGENTS.md ||
        err "AGENTS missing shared carry permission or safety proof: $carry_text"
done

# The headless implement workflow opens the draft and stops there: it cannot
# evaluate the live handoff check and merge queue. Assert the prohibition is stated
# rather than that the string is absent — the prohibition names the command.
grep -Fq 'gh pr create --draft' .github/workflows/claude-implement.yml ||
    err "claude-implement.yml does not open a draft PR"
grep -Fq 'NEVER run `gh pr ready`' .github/workflows/claude-implement.yml ||
    err "claude-implement.yml does not forbid promoting the draft it cannot gate"

# The Claude workflows are mention-only and claim-aware. A `labeled` trigger or
# a surviving `label_trigger:` input would reintroduce a start path with no
# actor for the sender allowlist to check, and the claude-plan/implement/review
# labels those paths used are retired (never provisioned by the registry). A
# claim without an `always()` release strands claim:claude on the issue every
# time a run fails or is cancelled, which is exactly when nobody is watching.
for claude_wf in claude-plan.yml claude-implement.yml claude-review.yml; do
    claude_wf_path=".github/workflows/$claude_wf"
    if [ "$claude_wf" = claude-review.yml ] && [ "$profile" != full ]; then
        [ ! -f "$claude_wf_path" ] || err "Claude review workflow rendered despite default opt-out"
        continue
    fi
    [ -f "$claude_wf_path" ] || {
        err "$claude_wf is missing"
        continue
    }
    if [ "$claude_wf" = claude-review.yml ]; then
        [ "$(grep -c 'use_sticky_comment: false' "$claude_wf_path")" = 2 ] ||
            err "Claude review must create a fresh comment in primary and fallback steps"
        ! grep -q 'use_sticky_comment: true' "$claude_wf_path" ||
            err "Claude review must not reuse a sticky completion comment"
    fi
    ! grep -q 'labeled' < <(awk '/^on:/,/^jobs:/' "$claude_wf_path") ||
        err "$claude_wf still accepts a labeled event trigger"
    ! grep -q 'label_trigger:' "$claude_wf_path" ||
        err "$claude_wf still passes label_trigger to claude-code-action"
    ! grep -Eq 'claude-(plan|implement|review)['\''"]' "$claude_wf_path" ||
        err "$claude_wf still consumes a retired claude-* workflow label"
    grep -Fq 'labels[]=claim:claude' "$claude_wf_path" ||
        err "$claude_wf does not apply claim:claude when the run starts"
    # The label has to be created where it is missing: a default rendered repo
    # provisions no labels at all, and the add-label endpoint does not create
    # one, so without this the claim silently never lands.
    grep -Fq "repos/\$GH_REPO/labels" "$claude_wf_path" ||
        err "$claude_wf never creates claim:claude, so an unprovisioned repo can never be claimed"
    # Release only what this run acquired: a target already carrying an
    # ownership marker belongs to whoever claimed it (often a live interactive
    # session), and releasing on step outcome alone would delete their claim.
    grep -Fq "if: always() && steps.claim.outputs.acquired == 'true'" "$claude_wf_path" ||
        err "$claude_wf does not release claim:claude on every terminal path, or releases a claim it never acquired"
    # The pre-claim test is a prefix, not an exact name: claim:claude:opus,
    # claim:codex, and transitional agent:* are all live ownership too, and an
    # exact match would add a second marker beside them.
    grep -Fq "grep -E '^(claim|agent):'" "$claude_wf_path" ||
        err "$claude_wf tests for an exact claim label, so a model-pinned or foreign claim reads as unclaimed"
    # A held target is a blocker for plan and implement: proceeding would put a
    # second worker on the issue. A review only reads and comments, so it runs
    # on a held target; section 9d6 runs its claim step to prove that. An
    # unprovable target is a blocker for all three.
    if [ "$claude_wf" != claude-review.yml ]; then
        grep -Fq '::error::#$TARGET is already claimed' "$claude_wf_path" ||
            err "$claude_wf proceeds past a claim held by someone else instead of refusing"
    fi
    grep -Fq '::error::could not read the labels' "$claude_wf_path" ||
        err "$claude_wf runs unclaimed when it cannot prove the target is free"
    grep -Fq '::error::could not apply claim:claude' "$claude_wf_path" ||
        err "$claude_wf runs unmarked when the claim label will not apply"
    # One repo-scoped group per target serializes the read-then-add, so two
    # mention runs cannot both read "unclaimed" and both proceed.
    grep -Fq 'group: claude-claim-' "$claude_wf_path" ||
        err "$claude_wf has no claim concurrency group — two runs could claim the same target at once"
    # A masked release failure is permanent — the next run sees the surviving
    # label, acquires nothing, and cleans nothing — so only a confirmed
    # not-found is benign and everything else has to go red.
    grep -Fq '::error::could not release claim:claude' "$claude_wf_path" ||
        err "$claude_wf never fails on an unreleased claim, so a stale marker would go unnoticed"
    grep -Fq '::notice::claim:claude was already gone' "$claude_wf_path" ||
        err "$claude_wf does not treat an already-absent claim label as a benign release"
    # A JOB timeout kills the runner and the always() cleanup with it, so the
    # long-running Claude step carries its own, shorter cap.
    grep -Eq '^ {8}timeout-minutes: [0-9]+$' "$claude_wf_path" ||
        err "$claude_wf has no step-level timeout — a job timeout would strand the claim"
done

# ── 9d6. the review workflow's claim step, run against a stand-in gh ──
# Text checks cannot show what the step does on each kind of target, so run the
# rendered step and the root copy. The stand-in logs every call and rejects one
# it does not know, and the whole log is compared, so a stray label write fails.
# `env -i` keeps the caller's credentials out of the step.
if [ "$profile" = full ]; then
    if have yq; then
        claim_dir="$(mktemp -d "${TMPDIR:-/tmp}/claude-review-claim.XXXXXX")"
        mkdir "$claim_dir/bin"
        cat >"$claim_dir/bin/gh" <<'GH'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$STUB_LOG"
case "$*" in
"api --paginate repos/acme/demo/issues/7/labels?per_page=100 --jq .[].name")
    [ "$STUB_FAIL" != read ] || exit 1
    printf '%s' "$STUB_LABELS"
    ;;
"api repos/acme/demo/labels "*) exit 1 ;; # the label already exists
"api repos/acme/demo/issues/7/labels -f labels[]=claim:claude") [ "$STUB_FAIL" != add ] ;;
*) exit 64 ;;
esac
GH
        chmod +x "$claim_dir/bin/gh"
        claim_read='api --paginate repos/acme/demo/issues/7/labels?per_page=100 --jq .[].name'
        claim_write='api repos/acme/demo/labels -f name=claim:claude -f color=006B75 -f description=Claimed by Claude
api repos/acme/demo/issues/7/labels -f labels[]=claim:claude'

        # claim_case NAME LABELS FAILING_CALL WANT_EXIT WANT_ACQUIRED WANT_CALLS
        claim_case() {
            : >"$claim_dir/calls"
            : >"$claim_dir/output"
            claim_status=0
            env -i PATH="$claim_dir/bin:$PATH" HOME="$claim_dir" TMPDIR="$TMPDIR" \
                GH_TOKEN=stand-in GH_REPO=acme/demo TARGET=7 GITHUB_OUTPUT="$claim_dir/output" \
                STUB_LOG="$claim_dir/calls" STUB_LABELS="$2" STUB_FAIL="$3" \
                bash -e "$claim_dir/step.sh" >"$claim_dir/log" 2>&1 || claim_status=$?
            if [ "$claim_status" != "$4" ] ||
                [ "$(cat "$claim_dir/output")" != "acquired=$5" ] ||
                [ "$(cat "$claim_dir/calls")" != "$6" ]; then
                err "claude-review claim step, $1 target ($claim_source): want exit $4, acquired=$5"
                echo "got exit $claim_status; step output, calls and log:" >&2
                cat "$claim_dir/output" "$claim_dir/calls" "$claim_dir/log" >&2
            fi
        }

        for claim_source in .github/workflows/claude-review.yml \
            "$repo_root/.github/workflows/claude-review.yml"; do
            # The text check on the release condition above reads only the
            # rendered workflow. Check both copies here: without the condition,
            # a review in this repo would delete a claim it does not own.
            release_if="$(yq -r '.jobs.review.steps[] |
                select(.run // "" | contains("labels/claim:claude")) | .if' "$claim_source")" ||
                release_if=""
            if [ -z "$release_if" ]; then
                err "$claim_source has no step that releases claim:claude"
            elif [ "$release_if" != "always() && steps.claim.outputs.acquired == 'true'" ]; then
                err "$claim_source releases a claim it may not have acquired; the release step's if is: $release_if"
            fi
            if ! yq -er '.jobs.review.steps[] | select(.id == "claim") | .run' \
                "$claim_source" >"$claim_dir/step.sh"; then
                err "$claim_source has no claim step to test"
                continue
            fi
            for claim_label in claim:claude claim:claude:opus claim:gpt agent:claude-code; do
                claim_case "held ($claim_label)" $'bug\n'"$claim_label" none 0 false "$claim_read"
            done
            claim_case free $'bug\ntier:standard\nsuggest:claude' none 0 true "$claim_read
$claim_write"
            claim_case unlabelled '' none 0 true "$claim_read
$claim_write"
            claim_case unreadable '' read 1 false "$claim_read"
            claim_case "free but unmarkable" bug add 1 false "$claim_read
$claim_write"
        done
    else
        required yq "claude-review claim step test" || fail=1
    fi
fi

# Required checks must run on the draft, or the gate has nothing to read.
for wf in .github/workflows/*.yml; do
    [ -f "$wf" ] || continue
    ! grep -Fq 'pull_request.draft' "$wf" ||
        err "$(basename "$wf") gates on draft state — required checks would skip the workbench"
done

# wranglerVersion double-pins Cloudflare Workers' version against the
# wrangler devDependency the lockfile already pins — the two drift apart
# because Renovate updates them in different groups (harmon-init#1347). The
# lockfile is the single source of truth; cloudflare/wrangler-action falls
# back to the pre-installed copy when wranglerVersion is omitted.
for wf in .github/workflows/*.yml; do
    [ -f "$wf" ] || continue
    ! grep -Fq 'wranglerVersion:' "$wf" ||
        err "$(basename "$wf") pins wranglerVersion — the wrangler devDependency in package.json is the single source of truth"
done
# The two halves of the `edited` split (harmon-init#1328). The build matrix
# must NOT re-run on a title/body edit — the readiness gate edits the body to
# tick deferred findings, and each edit otherwise put every concluded check
# back to pending. The closing-keyword guard MUST, because the title and body
# are its input. Assert both directions: either one alone is satisfiable by
# deleting the wrong trigger.
build_trigger="$(awk '/^on:/,/^jobs:/' .github/workflows/build.yml)"
grep -Fq 'types: [opened, synchronize, reopened]' <<<"$build_trigger" ||
    err "build.yml pull_request types must be [opened, synchronize, reopened]"
# Fixed-string with comments stripped — see test-ci-results.sh for why `\b`
# is avoided in a negative assertion, and why comments must go first.
! grep -v '^[[:space:]]*#' <<<"$build_trigger" | grep -F 'edited' >/dev/null ||
    err "build.yml re-runs the whole matrix on a PR title/body edit"
ck_trigger="$(awk '/^on:/,/^jobs:/' .github/workflows/closing-keywords.yml)"
grep -Fq 'types: [opened, edited, synchronize, reopened]' <<<"$ck_trigger" ||
    err "closing-keywords.yml must re-run when the PR title or body is edited"

# ── 9e. devcontainer machinery renders per the devcontainer answer ──
# minimal renders with devcontainer=false; every other profile has it on.
# The helper scripts are conditionally named, so a broken gate would either
# ship dead weight into devcontainer=false repos or drop them from real ones.
if [ "$profile" = "minimal" ]; then
    ! grep -Fq 'vscode.dev/redirect' README.md || err "README rendered a devcontainer badge with devcontainer=false"
    ! grep -Fq 'cloneInVolume' README.md || err "README rendered the local devcontainer fallback with devcontainer=false"
    [ ! -d .devcontainer ] || err ".devcontainer/ rendered but devcontainer=false"
    [ ! -f scripts/devcontainer-assert.sh ] || err "scripts/devcontainer-assert.sh rendered but devcontainer=false"
    [ ! -f scripts/devcontainer-smoke.sh ] || err "scripts/devcontainer-smoke.sh rendered but devcontainer=false"
    ! grep -q 'test:devcontainer:permissions' Taskfile.yml || err "test:devcontainer references rendered but devcontainer=false"
    grep -Fq '  test:hooks:' Taskfile.yml || err "test:hooks is missing with devcontainer=false"
    grep -Fq 'task: test:hooks' < <(awk '/^  verify:/,/^  # ── Quality Checks/' Taskfile.yml) ||
        err "verify does not run test:hooks with devcontainer=false"
    grep -Fq 'Codex adapter fixtures skipped (devcontainer assets absent)' scripts/test-hooks.sh ||
        err "test:hooks does not skip Codex adapter fixtures with devcontainer=false"
    if have task; then
        run_quiet minimal-hooks task --color=false test:hooks ||
            err "test:hooks fails with devcontainer=false"
    else
        required task "test:hooks with devcontainer=false" || fail=1
    fi
else
    grep -Fq 'label=Local%20Dev%20Container&message=Clone' README.md ||
        err "README missing the labeled local clone-in-volume fallback"
    grep -Fq 'vscode.dev/redirect?url=vscode%3A//ms-vscode-remote.remote-containers/cloneInVolume%3Furl%3Dhttps%3A//github.com/' README.md ||
        err "README local fallback is missing or not URL-encoded behind vscode.dev/redirect"
    if [ "$profile" = "full" ]; then
        grep -Fq 'label=Coder%20Dev%20Container&message=Open' README.md ||
            err "README missing the configured personal Coder devcontainer badge"
        grep -Fq 'vscode.dev/redirect?url=vscode%3A//vscode-remote/dev-container%2B7b22686f' README.md ||
            err "README personal badge does not wrap and encode the captured folder URI for the registered VS Code protocol"
    else
        ! grep -Fq 'label=Coder%20Dev%20Container&message=Open' README.md ||
            err "README rendered the personal Coder badge with no captured URI"
    fi
    [ -d .devcontainer ] || err ".devcontainer/ missing (devcontainer on for profile '$profile')"
    # A first scaffold lists the template source and the skills source, and
    # nothing else, as deletable defaults (#2346).
    related_active="$(grep -Ev '^[[:space:]]*(#|$)' .devcontainer/related-repos.txt | sort || true)"
    [ "$related_active" = $'evanharmon1/harmon-devkit\nevanharmon1/harmon-init' ] ||
        err ".devcontainer/related-repos.txt must list exactly harmon-init and harmon-devkit; active entries: ${related_active:-none}"
    [ -x scripts/devcontainer-assert.sh ] || err "scripts/devcontainer-assert.sh missing or not executable"
    [ -x scripts/devcontainer-smoke.sh ] || err "scripts/devcontainer-smoke.sh missing or not executable"
    if [ "$profile" = "full" ]; then
        [ -f .devcontainer/config/statusline-pr-lookup.enabled ] ||
            err "status-line PR lookup marker missing (use_statusline_pr_lookup=true)"
    else
        [ ! -f .devcontainer/config/statusline-pr-lookup.enabled ] ||
            err "status-line PR lookup marker rendered without explicit opt-in"
    fi
    # Run the rendered status-line suite as well as checking the conditional
    # marker itself. The suite exercises env-unset discovery from the marker,
    # so the default-off profiles must prove they make no fallback call while
    # the explicit opt-in profile proves they do.
    ./scripts/test-statusline.sh || err "rendered status-line fallback checks failed for profile '$profile'"
    [ -f .devcontainer/config/codex-managed-config.toml ] ||
        err "Codex managed baseline missing from devcontainer output"
    [ -x .devcontainer/config/codex-hooks/claude-compat.sh ] ||
        err "Codex Claude-hook adapter missing from devcontainer output"
    [ -x .devcontainer/config/codex-hooks/file-payload.sh ] ||
        err "Codex file-payload adapter missing from devcontainer output"
    [ -x .devcontainer/scripts/bot-autonomy.sh ] ||
        err "bot-autonomy.sh missing from devcontainer output"
    [ -x .devcontainer/config/bot-autonomy/codex-cli.sh ] ||
        err "bot-autonomy Codex module missing from devcontainer output"
    [ -x .devcontainer/config/bot-autonomy/claude-code.sh ] ||
        err "bot-autonomy Claude Code module missing from devcontainer output"
    [ -x .devcontainer/config/bot-autonomy/antigravity.sh ] ||
        err "bot-autonomy Antigravity module missing from devcontainer output"
    [ -x .devcontainer/config/bot-autonomy/opencode.sh ] ||
        err "bot-autonomy OpenCode module missing from devcontainer output"
    [ -f .devcontainer/config/bot-autonomy/aliases.json ] ||
        err "bot-autonomy alias table missing from devcontainer output"
    [ -f .devcontainer/config/bot-autonomy/unsupported.json ] ||
        err "bot-autonomy unsupported table missing from devcontainer output"
    [ -f .devcontainer/config/codex-managed-config.bot.toml ] ||
        err "Codex bot managed config missing from devcontainer output"
    [ -x scripts/test-bot-autonomy.sh ] ||
        err "test-bot-autonomy.sh missing from devcontainer output"
    grep -q -- '- task: test:bot-autonomy' Taskfile.yml ||
        err "verify task is missing the bot-autonomy registry-completeness test"
    # The AGENT posture (#1408) renders with every devcontainer, and its own
    # unit test — single source, Claude/Codex policy, env guard, Docker, and
    # egress — must pass against the RENDERED tree, where the agent
    # devcontainer.json is a jinja render rather than the root copy.
    for agent_file in .devcontainer/agent/devcontainer.json .devcontainer/agent/post-create.sh \
        .devcontainer/agent/post-start.sh .devcontainer/agent/agent-autonomy.sh \
        .devcontainer/config/agent/claude-managed-settings.json \
        .devcontainer/config/agent/codex-managed-config.toml .devcontainer/config/agent/harnesses.json \
        .devcontainer/egress-allowlist.txt .devcontainer/scripts/egress-allowlist.sh; do
        [ -f "$agent_file" ] || err "${agent_file} missing from devcontainer output (agent posture)"
    done
    [ -x scripts/test-agent-profile.sh ] ||
        err "test-agent-profile.sh missing from devcontainer output"
    grep -q -- '- task: test:agent-profile' Taskfile.yml ||
        err "verify task is missing the agent-posture unit test"
    grep -q '^  test:devcontainer:agent:' Taskfile.yml ||
        err "Taskfile is missing the agent devcontainer smoke task"
    if grep -Fq 'bot-autonomy.sh' < <(grep -Ev '^[[:space:]]*#' .devcontainer/agent/post-create.sh .devcontainer/agent/post-start.sh); then
        err "the agent posture calls bot-autonomy.sh (bot-only)"
    fi
    if [ -d .git ]; then
        # Under an exported agent marker, as Claude Code on the web runs (#1624).
        agent_test_out="$(env FOREMAN_DEVCONTAINER=agent bash scripts/test-agent-profile.sh 2>&1)" ||
            err "test-agent-profile.sh fails in the rendered repo: $(printf '%s' "$agent_test_out" | tail -n 3)"
    fi
    [ ! -e .devcontainer/scripts/enable-claude-bypass.sh ] ||
        err "retired enable-claude-bypass.sh still rendered"
    [ ! -e .devcontainer/scripts/enable-codex-bypass.sh ] ||
        err "retired enable-codex-bypass.sh still rendered"
    [ -f .devcontainer/config/codex-system-config.toml ] ||
        err "Codex system defaults config missing from devcontainer output"
    # Model and reasoning effort are overridable DEFAULTS, so a generated repo
    # must carry them in the /etc/codex/config.toml layer -- and must not carry
    # them in the managed layer, where Codex makes every key an unoverridable
    # requirement that silently downgrades `-c` (harmon-init#1186). An explicit
    # `-m` still worked; `-c model=` did not.
    grep -q '^model = "gpt-6.2-sol"$' .devcontainer/config/codex-system-config.toml ||
        err "Codex devcontainer default is not pinned to gpt-6.2-sol"
    grep -q '^model_reasoning_effort = "medium"$' .devcontainer/config/codex-system-config.toml ||
        err "Codex devcontainer default is not pinned to medium reasoning"
    for codex_boundary in codex-managed-config.toml codex-managed-config.bot.toml; do
        for codex_key in model model_reasoning_effort project_doc_max_bytes; do
            ! grep -Eq "^[[:space:]]*\"?${codex_key}\"?[[:space:]]*=" \
                ".devcontainer/config/${codex_boundary}" ||
                err "${codex_boundary} pins '${codex_key}' in the unoverridable managed layer;" \
                    "it belongs in codex-system-config.toml"
        done
        ! grep -Eq '^[[:space:]]*\[tui\]' ".devcontainer/config/${codex_boundary}" ||
            err "${codex_boundary} pins a [tui] table in the unoverridable managed layer"
    done
    grep -q '^sandbox_mode = "workspace-write"$' .devcontainer/config/codex-managed-config.toml ||
        err "Codex human devcontainer baseline does not enable workspace-write"
    ! grep -Eq 'session-start-context|post-edit-format|enforce-conventional-commits' \
        .devcontainer/config/codex-managed-config.toml ||
        err "system-managed Codex hooks delegate into checkout-controlled tasks"
    grep -q '^sandbox_mode = "danger-full-access"$' .devcontainer/config/codex-managed-config.bot.toml ||
        err "Codex bot managed config does not enable danger-full-access"
    grep -q '^approval_policy = "never"$' .devcontainer/config/codex-managed-config.bot.toml ||
        err "Codex bot managed config does not disable approval prompts"
    grep -Fq 'bot-autonomy.sh apply' .devcontainer/post-create.sh ||
        err "bot post-create does not call bot-autonomy.sh apply"
    grep -Fq 'bot-autonomy.sh verify' .devcontainer/post-create.sh ||
        err "bot post-create does not call bot-autonomy.sh verify"
    grep -Fq 'bot-autonomy.sh verify' .devcontainer/post-start.sh ||
        err "bot post-start does not call bot-autonomy.sh verify"
    if grep -Fq 'bot-autonomy.sh' < <(grep -Ev '^[[:space:]]*#' .devcontainer/dev/post-create.sh); then
        err "human dev profile calls bot-autonomy.sh (bot-only)"
    fi
    grep -q -- '- task: test:devcontainer:permissions' Taskfile.yml || err "ci task is missing the devcontainer permission assertion"

    # `task` must reach the RENDERED repo from a pinned release, never from the
    # go-task Feature — the Feature resolved "latest" through the anonymous
    # GitHub API at build time and flaked the required build check
    # (harmon-init#427). Asserted on the rendered output, not the root layer:
    # the devcontainer.json twins are jinja, so test:dogfood-parity cannot
    # byte-compare them, and template/ could reintroduce the Feature while the
    # root copy stays correct — shipping the flake to every consumer with
    # nothing here failing.
    for dc_cfg in .devcontainer/devcontainer.json .devcontainer/dev/devcontainer.json .devcontainer/agent/devcontainer.json; do
        [ -f "$dc_cfg" ] || continue
        ! grep -q 'features/go-task' "$dc_cfg" ||
            err "rendered $dc_cfg installs task via a devcontainer Feature (harmon-init#427)"
    done
    # No profile or provider wrapper may force CLAUDE_CODE_EFFORT_LEVEL: the
    # env var outranks Claude Code's settings.json, so a pinned value silently
    # overrides the user's saved effort and mid-session /model changes. The pin
    # was removed deliberately; asserted on the rendered output for the same
    # reason as the go-task Feature above — these twins are jinja, so the
    # parity gates cannot stop template/ from reintroducing the override while
    # the root copy stays correct. The providers wrapper renders only when
    # use_alternative_claude_providers is on, hence the existence guard.
    for dc_file in .devcontainer/devcontainer.json .devcontainer/dev/devcontainer.json \
        .devcontainer/agent/devcontainer.json .devcontainer/config/claude-providers.sh; do
        [ -f "$dc_file" ] || continue
        ! grep -q 'CLAUDE_CODE_EFFORT_LEVEL' "$dc_file" ||
            err "rendered $dc_file forces CLAUDE_CODE_EFFORT_LEVEL — effort selection belongs to Claude Code settings"
    done
    # The rendered Dockerfile must be a thin consumer of the shared image:
    # exactly the approved immutable tag@digest reference, the overlay
    # installer, and no consumer-side toolchain pins (those live only in
    # images/devcontainer; harmon-init#489/#504).
    grep -qE '^FROM ghcr\.io/evanharmon1/harmon-devcontainer:sha-[0-9a-f]{40}@sha256:[0-9a-f]{64}$' \
        .devcontainer/Dockerfile ||
        err "rendered .devcontainer/Dockerfile does not extend the approved immutable shared image reference"
    grep -q '^RUN /usr/local/sbin/install-harmon-repo-config$' .devcontainer/Dockerfile ||
        err "rendered .devcontainer/Dockerfile does not invoke the image overlay installer"
    ! grep -q '^ARG TASK_VERSION=' .devcontainer/Dockerfile ||
        err "rendered .devcontainer/Dockerfile still carries a consumer-side TASK_VERSION pin"
fi

# ── 9e1. Antigravity autonomy: module always present, policy Copier-gated ──
# The bot-autonomy antigravity module (and ensure-antigravity-cli.sh) always
# exist and are always CALLED, regardless of use_antigravity_cli — only the
# rendered HARMON_BOT_AUTONOMY_ANTIGRAVITY marker's VALUE varies by profile.
if [ -d .devcontainer ]; then
    [ -x .devcontainer/config/apply-antigravity-settings.sh ] ||
        err "Antigravity settings helper missing from devcontainer output"
    [ -x .devcontainer/config/ensure-antigravity-cli.sh ] ||
        err "Antigravity compatibility installer missing from devcontainer output"
    [ -f .devcontainer/config/antigravity-settings.json ] ||
        err "Antigravity policy defaults missing from devcontainer output"
    # The dev profile alone keeps a `gh pr merge` prompt, via a managed-settings
    # drop-in; bot and agent carry no merge guard (the ruleset is the boundary).
    jq -e '.permissions.ask == ["Bash(gh pr merge)", "Bash(gh pr merge:*)"]' \
        .devcontainer/config/claude-settings-dev.json >/dev/null 2>&1 ||
        err "dev Claude drop-in claude-settings-dev.json missing or does not ask exactly on gh pr merge"
    grep -Fq 'claude-settings-dev.json' .devcontainer/dev/post-create.sh ||
        err "dev post-create does not install the gh pr merge ask drop-in"
    if grep -Fq 'claude-settings-dev.json' .devcontainer/post-create.sh; then
        err "bot post-create installs the dev-only gh pr merge drop-in"
    fi
    if grep -Fq 'claude-settings-dev.json' .devcontainer/agent/post-create.sh; then
        err "agent post-create installs the dev-only gh pr merge drop-in"
    fi
    [ -f .devcontainer/config/antigravity-settings-dev.json ] ||
        err "balanced Antigravity dev policy defaults missing from devcontainer output"
    [ -x .devcontainer/config/bot-autonomy/antigravity.sh ] ||
        err "bot-autonomy Antigravity module missing from devcontainer output"
    [ ! -e .devcontainer/config/agy-autonomy.sh ] ||
        err "retired agy-autonomy.sh shell-function wrapper still rendered"
    if grep -Fq 'agy-autonomy.sh' .devcontainer/config/shell-aliases.sh; then
        err "shell-aliases still sources the retired Antigravity shell-function wrapper"
    fi
    grep -Fq 'ensure-antigravity-cli.sh' .devcontainer/post-create.sh ||
        err "bot post-create does not run ensure-antigravity-cli.sh (now unconditional)"
    if grep -Fq 'apply-antigravity-settings.sh' .devcontainer/post-create.sh; then
        err "bot post-create calls apply-antigravity-settings.sh directly (belongs to the bot-autonomy module now)"
    fi
    grep -Fq '"HARMON_BOT_AUTONOMY_ANTIGRAVITY"' .devcontainer/devcontainer.json ||
        err "bot devcontainer.json does not set the HARMON_BOT_AUTONOMY_ANTIGRAVITY marker"
    grep -Fq '"HARMON_BOT_AUTONOMY_ANTIGRAVITY"' .devcontainer/dev/devcontainer.json ||
        err "dev devcontainer.json does not set the HARMON_BOT_AUTONOMY_ANTIGRAVITY marker"
    # PATH is set in the Dockerfile (a working Docker ENV self-reference),
    # never via devcontainer.json's containerEnv: ${containerEnv:PATH} cannot
    # self-expand while Docker is creating the container — it is passed to
    # `docker run -e` literally, unresolved, which breaks the container.
    grep -Fq 'ENV PATH="/home/vscode/.local/bin:${PATH}"' .devcontainer/Dockerfile ||
        err "Dockerfile does not prepend ~/.local/bin onto PATH"
    # Match the JSON key specifically, not any mention of the string — the
    # file's own explanatory comment (kept for future editors) legitimately
    # names ${containerEnv:PATH} to say why it is NOT used here.
    if grep -Eq '^\s*"PATH"\s*:' .devcontainer/devcontainer.json; then
        err "bot devcontainer.json sets a PATH key in containerEnv — \${containerEnv:PATH} does not resolve at container-creation time"
    fi
    grep -Fq 'HARMON_BOT_AUTONOMY_ANTIGRAVITY' .devcontainer/dev/post-create.sh ||
        err "dev post-create does not branch on the HARMON_BOT_AUTONOMY_ANTIGRAVITY marker"
    grep -Fq 'apply-antigravity-settings.sh restore' .devcontainer/dev/post-create.sh ||
        err "dev post-create has no restore path for a disabled Antigravity option"
    if [ "$profile" = "full" ]; then
        grep -Fq '"HARMON_BOT_AUTONOMY_ANTIGRAVITY": "enabled"' .devcontainer/devcontainer.json ||
            err "bot devcontainer.json marker is not enabled for the opted-in profile"
        grep -Fq '"HARMON_BOT_AUTONOMY_ANTIGRAVITY": "enabled"' .devcontainer/dev/devcontainer.json ||
            err "dev devcontainer.json marker is not enabled for the opted-in profile"
        grep -Fq 'Antigravity autonomy is enabled' docs/guides/devcontainers.md ||
            err "devcontainer guide omits opted-in Antigravity account/policy guidance"
    else
        grep -Fq '"HARMON_BOT_AUTONOMY_ANTIGRAVITY": "disabled"' .devcontainer/devcontainer.json ||
            err "bot devcontainer.json marker is not disabled for the default-off profile"
        grep -Fq '"HARMON_BOT_AUTONOMY_ANTIGRAVITY": "disabled"' .devcontainer/dev/devcontainer.json ||
            err "dev devcontainer.json marker is not disabled for the default-off profile"
        grep -Fq 'Antigravity autonomy is off by default' docs/guides/devcontainers.md ||
            err "devcontainer guide omits default-off Antigravity posture"
    fi
    # AGY_CLI_DISABLE_AUTO_UPDATE is emitted unconditionally, never gated on
    # use_antigravity_cli (#1241 item 4): devcontainer-assert.sh's bot-profile
    # permission gate requires it regardless of that answer, and the variable
    # is harmless when the compatibility binary is never installed.
    grep -Fq '"AGY_CLI_DISABLE_AUTO_UPDATE": "true"' .devcontainer/devcontainer.json ||
        err "bot devcontainer.json does not unconditionally disable fallback Antigravity auto-updates"
    # The dev profile may apply its own balanced policy (antigravity-settings-dev.json)
    # but must never apply the bot's always-proceed policy (antigravity-settings.json).
    # Strip comment lines first so an explanatory comment naming the bot file is
    # not a false match; the regex then matches the bot filename but not "-dev.json".
    if grep -Eq 'antigravity-settings\.json' \
        < <(grep -Ev '^[[:space:]]*#' .devcontainer/dev/post-create.sh); then
        err "human dev profile applies the bot-only always-proceed Antigravity policy"
    fi
fi

# AC (#1241 item 4): a devcontainer=true, use_antigravity_cli=false render
# must pass `task test:devcontainer:permissions` unmodified straight out of
# the render — the env var devcontainer-assert.sh's bot-profile gate
# requires is now emitted unconditionally, never gated on the Copier answer
# that only ever toggles the HARMON_BOT_AUTONOMY_ANTIGRAVITY marker's value.
# A second, surgical render (only on the "full" pass, so this heavier check
# is paid for once, not per profile) rather than flipping "full" itself,
# which exists to maximize conditional coverage with the CLI turned ON.
if [ "$profile" = "full" ]; then
    agy_off_dest="$job_tmp/render-agy-off"
    # Reuse "full"'s own complete answer set (project_name and everything
    # else that has no Copier default) and override only the one flag under
    # test, rather than a bare devcontainer=true/use_antigravity_cli=false
    # pair that would leave every no-default question unanswered.
    if copier copy --trust --defaults --vcs-ref=HEAD \
        "${copier_flags[@]+"${copier_flags[@]}"}" \
        "${data_args[@]}" --data use_antigravity_cli=false \
        "$repo_root" "$agy_off_dest"; then
        (
            cd "$agy_off_dest"
            ./scripts/devcontainer-assert.sh unit
            ./scripts/test-devcontainer-git-ownership.sh
        ) || err "devcontainer=true, use_antigravity_cli=false render failed task test:devcontainer:permissions"
    else
        err "devcontainer=true, use_antigravity_cli=false render failed to generate"
    fi
fi

# A generated repository with second-model review ON and the devcontainer OFF:
# the pair the remote Codex policy guard's environment-example floor once broke,
# because the examples it wants render only with the devcontainer. A third
# surgical render (only on the "meta" pass, which already turns the review on)
# rather than a new profile; it overrides the two answers under test and turns
# Foreman off, which copier.yml requires without a devcontainer.
if [ "$profile" = "meta" ]; then
    nodc_dest="$job_tmp/render-codex-no-devcontainer"
    if copier copy --trust --defaults --vcs-ref=HEAD \
        "${copier_flags[@]+"${copier_flags[@]}"}" \
        "${data_args[@]}" --data devcontainer=false --data use_foreman=false \
        "$repo_root" "$nodc_dest"; then
        [ ! -d "$nodc_dest/.devcontainer" ] ||
            err "the Codex-on/devcontainer-off render still has a .devcontainer"
        if [ ! -x "$nodc_dest/scripts/test-remote-codex-policy.sh" ]; then
            err "the Codex-on/devcontainer-off render has no executable remote Codex policy guard"
        else
            (cd "$nodc_dest" && ./scripts/test-remote-codex-policy.sh) ||
                err "the remote Codex policy guard fails in a Codex-on/devcontainer-off render"
        fi
    else
        err "use_codex_review=true, devcontainer=false render failed to generate"
    fi
fi

# ── Fly.io Sprites opt-in (#1411) ─────────────────────────────────────
# Paid SaaS defaults off: only `full` answers use_fly_sprites=true, and there the
# rendered generator must pass the same derivation test the root runs, against
# the RENDERED project's own allowlist. Every other profile renders with the
# default and must contain nothing for Sprites.
if [ "$profile" = "full" ]; then
    if [ ! -x "$dest/sprites/network-policy.sh" ]; then
        err "use_fly_sprites=true did not render an executable sprites/network-policy.sh"
    else
        "$repo_root/scripts/test-sprites-policy.sh" "$dest/sprites" >"$job_tmp/sprites-policy.log" 2>&1 ||
            err "the rendered Sprites network-policy generator fails test-sprites-policy: $(tail -3 "$job_tmp/sprites-policy.log")"
    fi
else
    [ ! -e "$dest/sprites" ] || err "profile '$profile' rendered sprites/ without opting in to use_fly_sprites"
fi
# The allowlist the policy is generated from ships only with the devcontainer,
# so the opt-in must be refused without it rather than render a generator with
# nothing to read. `minimal` already turns the devcontainer off.
if [ "$profile" = "minimal" ]; then
    sprites_nodc_dest="$job_tmp/render-sprites-no-devcontainer"
    if copier copy --trust --defaults --vcs-ref=HEAD \
        "${copier_flags[@]+"${copier_flags[@]}"}" \
        "${data_args[@]}" --data use_fly_sprites=true \
        "$repo_root" "$sprites_nodc_dest" >"$job_tmp/sprites-nodc.log" 2>&1; then
        err "use_fly_sprites=true was accepted with devcontainer=false"
    elif ! grep -q 'Enable DEVCONTAINER before FLY.IO SPRITES' "$job_tmp/sprites-nodc.log"; then
        err "use_fly_sprites=true, devcontainer=false failed for a reason other than the opt-in validator: $(tail -3 "$job_tmp/sprites-nodc.log")"
    fi
fi

# ── 9e1b. Copilot CLI / pi / oh-my-pi bot-autonomy modules ────────────────
# Same "module always present, policy Copier-gated" contract as 9e1, with two
# differences this section exists to pin down: Copilot's marker AND its
# COPILOT_ALLOW_ALL variable are rendered into the BOT twin only (Antigravity's
# marker goes into both), and COPILOT_ALLOW_ALL is rendered as an explicit
# literal in BOTH states rather than omitted when off — an omitted key would
# let a stale out-of-band value in the --env-file survive a disabled render.
if [ -d .devcontainer ]; then
    for module in copilot-cli pi oh-my-pi; do
        [ -x ".devcontainer/config/bot-autonomy/${module}.sh" ] ||
            err "bot-autonomy ${module} module missing from devcontainer output"
    done
    # Each slug now resolves to its own module, so a stale unsupported entry
    # would leave it doubly covered (bot-autonomy.sh coverage fails that).
    for slug in copilot-cli pi oh-my-pi; do
        if grep -Fq "\"${slug}\":" .devcontainer/config/bot-autonomy/unsupported.json; then
            err "${slug} still has an unsupported entry even though its module renders"
        fi
    done
    grep -Fq '"HARMON_BOT_AUTONOMY_COPILOT"' .devcontainer/devcontainer.json ||
        err "bot devcontainer.json does not set the HARMON_BOT_AUTONOMY_COPILOT marker"
    grep -Fq '"COPILOT_ALLOW_ALL"' .devcontainer/devcontainer.json ||
        err "bot devcontainer.json omits COPILOT_ALLOW_ALL — it must be rendered as an explicit literal in BOTH states"
    # The dev twin must carry NEITHER key at whatever the answer is: nothing
    # there reads the marker, and COPILOT_ALLOW_ALL would hand a human's own
    # interactive Copilot session full allow-all permissions.
    if grep -Fq '"HARMON_BOT_AUTONOMY_COPILOT"' .devcontainer/dev/devcontainer.json; then
        err "dev devcontainer.json carries the bot-only HARMON_BOT_AUTONOMY_COPILOT marker"
    fi
    if grep -Fq '"COPILOT_ALLOW_ALL"' .devcontainer/dev/devcontainer.json; then
        err "dev devcontainer.json carries COPILOT_ALLOW_ALL — a human's interactive Copilot session must never be allow-all"
    fi
    # The agent posture refuses Copilot outright and pins allow-all OFF,
    # whatever use_copilot_cli answered.
    if grep -Fq '"HARMON_BOT_AUTONOMY_COPILOT"' .devcontainer/agent/devcontainer.json; then
        err "agent devcontainer.json carries the bot-only HARMON_BOT_AUTONOMY_COPILOT marker"
    fi
    grep -Fq '"COPILOT_ALLOW_ALL": "false"' .devcontainer/agent/devcontainer.json ||
        err "agent devcontainer.json does not pin COPILOT_ALLOW_ALL to false"
    # Fixture-seeded state these modules' verify reads lives on named volumes,
    # so a smoke run must not contaminate (or be contaminated by) a real one.
    for volume in copilot-config pi-config omp-config; do
        for config in .devcontainer/devcontainer.json .devcontainer/dev/devcontainer.json; do
            grep -Eq "\"source=${volume}-[^\"]*\\\$\{localEnv:HARMON_DEVCONTAINER_SMOKE_VOLUME_SUFFIX\}" "$config" ||
                err "${config}'s ${volume} mount carries no smoke-isolation volume suffix"
        done
    done
    if [ "$profile" = "full" ]; then
        grep -Fq '"HARMON_BOT_AUTONOMY_COPILOT": "enabled"' .devcontainer/devcontainer.json ||
            err "bot devcontainer.json Copilot marker is not enabled for the opted-in profile"
        grep -Fq '"COPILOT_ALLOW_ALL": "true"' .devcontainer/devcontainer.json ||
            err "bot devcontainer.json does not render COPILOT_ALLOW_ALL as the exact literal \"true\" for the opted-in profile"
        grep -Fq 'Copilot CLI autonomy is enabled' docs/guides/devcontainers.md ||
            err "devcontainer guide omits opted-in Copilot CLI account/policy guidance"
    else
        # Default-off must be PROVEN on every other devcontainer-enabled
        # profile, not assumed from `full` being the only opt-in.
        grep -Fq '"HARMON_BOT_AUTONOMY_COPILOT": "disabled"' .devcontainer/devcontainer.json ||
            err "bot devcontainer.json Copilot marker is not disabled for the default-off profile"
        grep -Fq '"COPILOT_ALLOW_ALL": "false"' .devcontainer/devcontainer.json ||
            err "bot devcontainer.json does not render COPILOT_ALLOW_ALL as the exact literal \"false\" for the default-off profile"
        grep -Fq 'Copilot CLI autonomy is off by default' docs/guides/devcontainers.md ||
            err "devcontainer guide omits default-off Copilot CLI posture"
    fi
fi

# ── 9e2. alt-model providers render per use_alternative_claude_providers ──
# Only `full` opts in; every other devcontainer-on profile uses the default
# (off). The provider launcher file is jinja-gated by filename, and the five
# API keys are gated inside each devcontainer.json initializeCommand — assert
# both appear/disappear together so a broken gate can't ship paid-provider
# wiring into opted-out repos, where the bypassPermissions bot would then read
# live paid keys (AGENTS.md paid-SaaS default-off hard rule). Skipped when
# devcontainer=false: there is no .devcontainer to gate (asserted by 9e).
if [ -d .devcontainer ]; then
    if [ "$profile" = "full" ]; then
        [ -f .devcontainer/config/claude-providers.sh ] ||
            err ".devcontainer/config/claude-providers.sh missing (use_alternative_claude_providers=true)"
        for dc_cfg in .devcontainer/devcontainer.json .devcontainer/dev/devcontainer.json .devcontainer/agent/devcontainer.json; do
            [ -f "$dc_cfg" ] || continue
            grep -q 'KIMI_API_KEY MOONSHOT_API_KEY DEEPSEEK_API_KEY ZAI_API_KEY QWEN_API_KEY' "$dc_cfg" ||
                err "$dc_cfg initializeCommand omits the provider keys (use_alternative_claude_providers=true)"
        done
    else
        [ ! -f .devcontainer/config/claude-providers.sh ] ||
            err ".devcontainer/config/claude-providers.sh rendered but use_alternative_claude_providers is off"
        for dc_cfg in .devcontainer/devcontainer.json .devcontainer/dev/devcontainer.json .devcontainer/agent/devcontainer.json; do
            [ -f "$dc_cfg" ] || continue
            # Each key checked independently, not as one contiguous string: a
            # whole-sequence grep only catches all five keys leaking together,
            # so a single leaked key (e.g. only QWEN_API_KEY, if a future edit
            # ever regressed just its own gate) would pass silently.
            for leaked_key in KIMI_API_KEY MOONSHOT_API_KEY DEEPSEEK_API_KEY ZAI_API_KEY QWEN_API_KEY; do
                ! grep -q "$leaked_key" "$dc_cfg" ||
                    err "$dc_cfg initializeCommand includes $leaked_key but use_alternative_claude_providers is off"
            done
        done
    fi
fi

# ── 9f. .prettierignore: web-app-only entries are gated by project type ──
# TanStack/Convex ignores (routeTree.gen.ts, convex/_generated, .convex) must
# render for web-app and must NOT leak into other node project types.
if [ -f .prettierignore ]; then
    if [ "$profile" = "webapp" ] || [ "$profile" = "meta" ]; then # project_type=web-app
        grep -q 'convex/_generated/' .prettierignore || err ".prettierignore missing web-app entries (convex/_generated) for project_type=web-app"
        grep -q 'src/routeTree.gen.ts' .prettierignore || err ".prettierignore missing web-app entries (routeTree.gen.ts) for project_type=web-app"
    else
        ! grep -q 'convex\|routeTree' .prettierignore || err ".prettierignore leaks web-app-only entries into profile '$profile'"
    fi
fi

# ── 9g. release-content guard renders per use_release_please + paths ──
# The guard SCRIPT + unit test are gated on use_release_please; the WORKFLOW and
# the guard:release-title task additionally need a non-empty release_content_paths.
# 'minimal' has use_release_please=false (nothing renders); 'full' sets
# release_content_paths (everything renders); the rest default to "" (script +
# unit test present, but no workflow wired). Assert they move together so a broken
# gate can't ship silently.
if [ "$profile" = "minimal" ]; then # use_release_please=false
    [ ! -f scripts/require-release-title.sh ] || err "require-release-title.sh rendered but use_release_please=false"
    [ ! -f scripts/test-release-title.sh ] || err "test-release-title.sh rendered but use_release_please=false"
    ! grep -q 'test:release-title' Taskfile.yml || err "test:release-title task rendered but use_release_please=false"
    [ ! -f .github/workflows/release-content-guard.yml ] || err "release-content-guard.yml rendered but use_release_please=false"
elif [ "$profile" = "full" ]; then # use_release_please on + release_content_paths set
    [ -x scripts/require-release-title.sh ] || err "require-release-title.sh missing or not executable (use_release_please on)"
    grep -q 'test:release-title' Taskfile.yml || err "test:release-title task missing (use_release_please on)"
    [ -f .github/workflows/release-content-guard.yml ] || err "release-content-guard.yml missing (release_content_paths set)"
    grep -q '^  guard:release-title:' Taskfile.yml || err "guard:release-title task missing (release_content_paths set)"
    grep -q 'RELEASE_CONTENT_PATHS: "src docs"' Taskfile.yml || err "guard:release-title missing the configured RELEASE_CONTENT_PATHS"
else # use_release_please default on, release_content_paths="" (guard present, unwired)
    [ -x scripts/require-release-title.sh ] || err "require-release-title.sh missing (use_release_please on)"
    grep -q 'test:release-title' Taskfile.yml || err "test:release-title task missing (use_release_please on)"
    [ ! -f .github/workflows/release-content-guard.yml ] || err "release-content-guard.yml rendered but release_content_paths empty"
    # Anchored to a DEFINITION or an INVOCATION: an unanchored match also fires
    # on prose in a comment, which is not a rendered task.
    ! grep -Eq '^ *(- task: )?guard:release-title:?$' Taskfile.yml ||
        err "guard:release-title task rendered but release_content_paths empty"
fi

# ── 9h. Terraform lint contract renders per include_terraform ───────
# `task check` must actually REACH fmt + TFLint + Checkov — a defined-but-
# unreachable leaf task is not lint coverage, and a task calling a binary the
# gate job never provisions is a red CI run waiting to happen. Asserted with
# `task --dry` (the same reachability probe harmon-devkit's verify-applied.sh
# runs against a standardized repo) so the two cannot disagree.
# Gated on the ANSWER, not the profile name: `full` sets include_terraform
# explicitly, but `iac` inherits it from project_type's default, and a future
# profile could do either.
# branch-protection.md embeds a copy of the ruleset and tells the reader to
# "keep the two in sync" — prose that had already drifted (the copy was missing
# codeql-verify). Consumers audit and hand-replicate from that block, so a stale
# copy silently tells them to leave a required gate off. Compare the two sets.
python3 - <<'PY' || err "docs/architecture/branch-protection.md's mirrored ruleset disagrees with the real one (see stderr)"
import json, pathlib, re, sys

real = json.loads(
    pathlib.Path(".github/Branch Protection Ruleset - Protect Main.json").read_text()
)
doc = pathlib.Path("docs/architecture/branch-protection.md").read_text()
block = re.search(r"```json\n(.*?)```", doc, re.S)
if not block:
    print("  no json block in branch-protection.md", file=sys.stderr)
    sys.exit(1)
try:
    mirrored = json.loads(block.group(1))
except json.JSONDecodeError as exc:
    print(f"  the mirrored ruleset is not valid JSON: {exc}", file=sys.stderr)
    sys.exit(1)


def contexts(spec):
    return {
        c["context"]
        for r in spec.get("rules", [])
        if r["type"] == "required_status_checks"
        for c in r["parameters"]["required_status_checks"]
    }


missing = contexts(real) - contexts(mirrored)
extra = contexts(mirrored) - contexts(real)
for name in sorted(missing):
    print(f"  the doc's copy is missing required check: {name}", file=sys.stderr)
for name in sorted(extra):
    print(f"  the doc's copy requires a check the ruleset does not: {name}", file=sys.stderr)
sys.exit(1 if (missing or extra) else 0)
PY

python3 - <<'PY' || err "rendered ruleset or its documentation mirror lost the unattributed-changes approval flag"
import json, pathlib, sys


def pull_request_rule(spec, label):
    rules = [r for r in spec.get("rules", []) if r.get("type") == "pull_request"]
    if len(rules) != 1:
        print(f"  {label} must contain exactly one pull_request rule", file=sys.stderr)
        sys.exit(1)
    return rules[0]


real = json.loads(
    pathlib.Path(".github/Branch Protection Ruleset - Protect Main.json").read_text()
)
doc = pathlib.Path("docs/architecture/branch-protection.md").read_text()
start = doc.find("```json\n")
end = doc.find("```", start + 8)
if start < 0 or end < 0:
    print("  branch-protection.md has no JSON mirror", file=sys.stderr)
    sys.exit(1)
mirrored = json.loads(doc[start + 8 : end])
for spec, label in ((real, "rendered ruleset"), (mirrored, "documentation mirror")):
    if pull_request_rule(spec, label)["parameters"].get(
        "require_extra_approval_for_unattributed_changes"
    ) is not True:
        print(f"  {label} is missing the enabled unattributed-changes approval flag", file=sys.stderr)
        sys.exit(1)
PY

if grep -Eq '^include_terraform:[[:space:]]+(true|yes)$' .copier-answers.yml; then
    [ -f .tflint.hcl ] || err ".tflint.hcl missing (include_terraform=true)"
    grep -q 'plugin "terraform"' .tflint.hcl || err ".tflint.hcl does not enable the bundled terraform ruleset"
    grep -q '^  lint:terraform:tflint:' Taskfile.yml || err "lint:terraform:tflint task missing (include_terraform=true)"
    grep -q '^  lint:terraform:security:' Taskfile.yml || err "lint:terraform:security task missing (include_terraform=true)"
    grep -q 'terraform-linters/setup-tflint@' .github/actions/setup/action.yml ||
        err "composite setup action does not provision TFLint — the gate job would fail on 'tflint: command not found'"
    grep -q '^brew "tflint"' Brewfile || err "Brewfile is missing tflint (local half of the lint contract)"
    if have yq; then
        yq -e '.pre-commit.commands.terraform.env | (.SSH_ASKPASS_REQUIRE == "force" and
            (.GIT_TERMINAL_PROMPT | tag) == "!!str" and .GIT_TERMINAL_PROMPT == "0")' lefthook.yml >/dev/null ||
            err "terraform must force SSH askpass and disable Git terminal prompts in the pre-commit hook"
        yq -e '.pre-push.commands.terraform-validate.env.SSH_ASKPASS_REQUIRE == "force"' lefthook.yml >/dev/null ||
            err "terraform-validate must force SSH askpass in the pre-push hook"
    else
        required yq "Terraform hook SSH and Git prompt checks" || fail=1
    fi
    if have task; then
        if [ "$profile" = iac ]; then
            # Start without providers. A second validation must work offline.
            tf_bin="$job_tmp/tf-bin"
            mkdir -p "$tf_bin"
            cat >"$tf_bin/terraform" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"$TF_TEST_LOG"
[ -z "${GIT_DIR+x}${GIT_WORK_TREE+x}${GIT_INDEX_FILE+x}" ] || exit 1
if [ "$2" = validate ] && [ -n "${TF_TEST_FAIL:-}" ]; then
    echo "invalid resource reference" >&2
    exit 1
fi
case "$2" in
    validate) [ -d terraform/.terraform ] && echo "Terraform validation passed" ;;
    init)
        [ "${GIT_TERMINAL_PROMPT:-}" = 0 ] || exit 1
        [ "${GIT_SSH_COMMAND-unset}" = "${TF_TEST_SSH-unset}" ] || exit 1
        [ "${TF_TEST_FAIL:-}" != init ] || exit 1
        mkdir -p terraform/.terraform
        ;;
    *) exit 1 ;;
esac
EOF
            chmod +x "$tf_bin/terraform"
            [ ! -e terraform/.terraform ] || err "expected a fresh Terraform checkout"
            tf_validate="-chdir=terraform validate -no-color"
            tf_init="-chdir=terraform init -backend=false -input=false -lockfile=readonly -no-color"
            unset TF_DATA_DIR GIT_TERMINAL_PROMPT GIT_SSH_COMMAND GIT_SSH
            for tf_run in fresh offline; do
                GIT_DIR=caller GIT_WORK_TREE=caller GIT_INDEX_FILE=caller \
                    PATH="$tf_bin:$PATH" TF_TEST_LOG="$tf_bin/$tf_run" task validate >"$tf_bin/output" 2>&1 ||
                    err "task validate failed on the $tf_run Terraform checkout"
            done
            [ "$(cat "$tf_bin/fresh")" = "$(printf '%s\n' "$tf_validate" "$tf_init" "$tf_validate")" ] ||
                err "fresh validation must install locked providers without backend access"
            [ "$(cat "$tf_bin/offline")" = "$tf_validate" ] ||
                err "working Terraform checkout must validate once without init"
            [ "$(grep -cF 'Terraform validation passed' "$tf_bin/output")" = 1 ] ||
                err "task validate must show successful validation once"

            for tf_data in "" "$tf_bin/custom-data"; do
                tf_dir=${tf_data:-terraform/.terraform}
                mkdir -p "$tf_dir"
                touch "$tf_dir/terraform.tfstate"
                : >"$tf_bin/backend"
                if PATH="$tf_bin:$PATH" TF_DATA_DIR="$tf_data" TF_TEST_LOG="$tf_bin/backend" TF_TEST_FAIL=validate task validate >"$tf_bin/output" 2>&1; then
                    err "task validate ignored invalid configuration with a configured backend"
                fi
                grep -qF 'invalid resource reference' "$tf_bin/output" || err "missing configured backend validation error"
                grep -qF 'run `terraform -chdir=terraform init`' "$tf_bin/output" || err "missing manual init hint"
                [ "$(cat "$tf_bin/backend")" = "$tf_validate" ] || err "configured backend must prevent automatic init"
                rm "$tf_dir/terraform.tfstate"
                rmdir "$tf_dir"
            done
            if PATH="$tf_bin:$PATH" TF_TEST_LOG="$tf_bin/failed" TF_TEST_FAIL=init task validate >"$tf_bin/output" 2>&1; then
                err "task validate ignored a failed init"
            fi
            grep -qxF -- "$tf_init" "$tf_bin/failed" || err "missing failed init attempt"
            grep -qF 'invalid resource reference' "$tf_bin/output" || err "init hid the validation error"
            if PATH="$tf_bin:$PATH" TF_TEST_LOG="$tf_bin/invalid" TF_TEST_FAIL=validate \
                GIT_SSH_COMMAND="ssh -i key" TF_TEST_SSH="ssh -i key" task validate >"$tf_bin/output" 2>&1; then
                err "task validate ignored invalid configuration after successful init"
            fi
            [ "$(cat "$tf_bin/invalid")" = "$(printf '%s\n' "$tf_validate" "$tf_init" "$tf_validate")" ] ||
                err "task validate must recheck the configuration after init"
            grep -qF 'invalid resource reference' "$tf_bin/output" || err "missing validation error after init"
            rmdir terraform/.terraform
        fi

        for tf_task in lint:terraform check; do
            tf_dry="$(task --color=false --dry "$tf_task" 2>&1 || true)"
            for tf_contract in 'terraform fmt -check' 'tflint --recursive' 'checkov==' 'checkov -d'; do
                grep -qF -- "$tf_contract" <<<"$tf_dry" ||
                    err "task ${tf_task} does not reach the Terraform contract '${tf_contract}'"
            done
        done
        # The provider-lock check must be reachable from `check`, not just
        # `validate`: an iac repo has no `build-test` job, so nothing in CI runs
        # `task validate` and a lock check there would never gate a PR.
        for lock_entry in lint:terraform check; do
            lock_dry="$(task --color=false --dry "$lock_entry" 2>&1 || true)"
            grep -qE 'terraform-provider-locks\.sh[[:space:]]+check[[:space:]]+[^[:space:]]' \
                <<<"$lock_dry" ||
                err "task ${lock_entry} does not reach the Terraform provider-lock check helper"
        done
        lock_update_dry="$(task --color=false --dry terraform:providers:lock 2>&1 || true)"
        grep -qE 'terraform-provider-locks\.sh[[:space:]]+update[[:space:]]+[^[:space:]]' \
            <<<"$lock_update_dry" ||
            err "task terraform:providers:lock does not reach the explicit lock update helper"
    else
        required task "Terraform lint reachability" || fail=1
    fi
    # The lock helper and its hermetic regression must ship, be executable, and
    # actually establish both platforms — a committed lock file proves nothing
    # about which platforms it covers.
    for lock_script in scripts/terraform-provider-locks.sh scripts/test-terraform-provider-locks.sh; do
        [ -f "$lock_script" ] || err "$lock_script missing (include_terraform=true)"
        [ -x "$lock_script" ] || err "$lock_script is not executable"
    done
    for lock_contract in 'providers lock' '-platform=darwin_arm64' '-platform=linux_amd64'; do
        grep -qF -- "$lock_contract" scripts/terraform-provider-locks.sh ||
            err "scripts/terraform-provider-locks.sh does not establish '$lock_contract'"
    done
    run_quiet tf-provider-locks ./scripts/test-terraform-provider-locks.sh ||
        err "scripts/test-terraform-provider-locks.sh fails its hermetic lock-process checks"
    grep -q 'test-terraform-provider-locks.sh' scripts/test-tasks.sh ||
        err "test-tasks.sh does not run the provider-lock regression"

    # ── The terraform-verify wedge guard ────────────────────────────
    # terraform-verify is (or is about to become) a REQUIRED status check. A
    # required check that does not report blocks the merge forever, so the
    # workflow must NOT filter itself out by path — it has to run on every
    # event and decide internally. These two assertions are the ones that keep
    # a future edit from silently re-wedging every PR in a consumer repo.
    tf_workflow=".github/workflows/terraform.yml"
    [ -f "$tf_workflow" ] || err "$tf_workflow missing (include_terraform=true)"
    python3 - "$tf_workflow" <<'PY' || err "the Terraform workflow would wedge a required terraform-verify check (see stderr)"
import sys, pathlib, re

text = pathlib.Path(sys.argv[1]).read_text()
# The `on:` block only — a `paths:` key inside a job step is unrelated.
head = text.split("\njobs:", 1)[0]
problems = []
if re.search(r"^\s+paths(-ignore)?:", head, re.M):
    problems.append(
        "the `on:` block has a paths filter — the workflow would not report on "
        "unrelated PRs, and a required check that never reports blocks the merge"
    )
for trigger in ("push:", "pull_request:", "merge_group:", "workflow_dispatch:"):
    if not re.search(r"^\s+%s" % re.escape(trigger), head, re.M):
        problems.append(f"the `on:` block is missing the {trigger[:-1]} trigger")
for problem in problems:
    print(f"  {problem}", file=sys.stderr)
sys.exit(1 if problems else 0)
PY
    grep -qE '^  terraform-verify:' "$tf_workflow" ||
        err "$tf_workflow has no terraform-verify aggregate job"
    # Execute the rendered scripts with a saved-plan fixture and a mock API.
    # Neither provider credentials nor a live pull request belong in this test.
    if have yq && have node; then
        yq -o=json '.' "$tf_workflow" >"$job_tmp/terraform.json"
        node - "$job_tmp/terraform.json" <<'JS' || err "Terraform PR plan comment contract failed"
const assert = require('node:assert/strict')
const workflow = JSON.parse(require('node:fs').readFileSync(process.argv[2], 'utf8'))
const { jobs } = workflow
const plan = jobs['terraform-plan-apply']
const preview = plan.steps.find(s => s.id === 'preview')
const comment = jobs['terraform-plan-comment']
const verify = jobs['terraform-verify']
const [publish] = comment.steps
assert.deepEqual(workflow.permissions, { contents: 'read' })
for (const job of Object.values(jobs)) {
  if (job !== comment) assert.equal(job.permissions?.['pull-requests'], undefined)
}
assert.deepEqual(comment.permissions, { 'pull-requests': 'write' })
assert.equal(comment.steps.length, 1)
assert.equal(comment.needs, 'terraform-plan-apply')
assert.equal(comment.if.trim(), "!cancelled() && github.event_name == 'pull_request' && " +
  "github.event.pull_request.head.repo.full_name == github.repository && vars.TERRAFORM_CI_ENABLED == 'true'")
assert.ok(verify.needs.includes('terraform-plan-comment'))
assert.ok(verify.steps.some(s => s.run?.includes('check_skipped terraform-plan-comment "$COMMENT_RESULT"')))
const gate = verify.steps.find(s => s.run?.includes('terraform-plan-comment=${COMMENT_RESULT}'))
assert.equal(gate.if, "github.event_name == 'pull_request' && env.IS_FORK != 'true' && vars.TERRAFORM_CI_ENABLED == 'true'")
assert.equal(gate.env.EXPECTED_RESULT, 'success', 'retirement failures must block even when planning skipped')
assert.equal(verify.env.COMMENT_RESULT, '${{ needs.terraform-plan-comment.result }}')
assert.equal(preview.if, "github.event_name == 'pull_request'")
assert.equal(plan.outputs.plan, '${{ steps.preview.outputs.plan }}')
assert.equal(plan.outputs.attempt, '${{ github.run_attempt }}')
assert.equal(publish.env.PLAN, '${{ needs.terraform-plan-apply.outputs.plan }}')
assert.equal(publish.env.PLAN_ATTEMPT, '${{ needs.terraform-plan-apply.outputs.attempt }}')
assert.equal(publish.env.RESULT, '${{ needs.terraform-plan-apply.result }}')
assert.match(plan.steps.find(s => s.name === 'Plan summary').run,
  /terraform -chdir=terraform show -no-color "\$TF_PLAN_DIR\/tfplan" \\\s+>"\$TF_PLAN_DIR\/tfplan\.txt"/)
const AsyncFunction = Object.getPrototypeOf(async function () {}).constructor
function script(step) {
  assert.match(step.uses, /^actions\/github-script@[a-f0-9]{40}$/)
  assert.ok(!step.with.script.includes('${{'), 'never interpolate output into JavaScript')
  return new AsyncFunction('github', 'context', 'core', 'process', 'require', step.with.script)
}
const prepare = script(preview)
const post = script(publish)
async function render(text) {
  const outputs = {}
  const core = { setOutput: (key, value) => { outputs[key] = value } }
  await prepare(null, null, core, { env: { TF_PLAN_DIR: '/private' } }, name => {
    assert.equal(name, 'fs')
    return { readFileSync(file, encoding) {
      assert.equal(file, '/private/tfplan.txt')
      assert.equal(encoding, 'utf8')
      return text
    } }
  })
  return outputs.plan
}

const repo = { owner: 'owner', repo: 'repo' }
const head = { sha: 'a'.repeat(40) }
const base = { ref: 'main', sha: 'b'.repeat(40) }
const context = { repo, serverUrl: 'https://github.com', runId: 123, sha: 'c'.repeat(40),
  payload: { pull_request: { number: 9, base, head } } }
async function run(PLAN, comments = [], live = {}, RESULT = 'success', expectedLookups = 1) {
  const writes = []
  let lookups = 0
  const issues = {
    listComments() { assert.fail('must paginate') },
    createComment: args => writes.push(args),
    updateComment: args => writes.push(args),
  }
  const github = {
    rest: { issues, pulls: { get(args) {
      lookups++
      assert.deepEqual(args, { ...repo, pull_number: 9 })
      return { data: { state: 'open', base, head, ...live } }
    } } },
    paginate(method, args) {
      assert.equal(method, issues.listComments)
      assert.deepEqual(args, { ...repo, issue_number: 9, per_page: 100 })
      return comments
    },
  }
  const env = { PLAN, RESULT, PLAN_ATTEMPT: '1', GITHUB_RUN_ATTEMPT: '2' }
  await post(github, context, { setFailed(message) {
    if (message.includes('Stale')) assert.deepEqual(writes, [])
    assert.fail(message)
  } }, { env })
  assert.equal(lookups, expectedLookups)
  return writes
}

async function test() {
  const summary = 'Plan: 1 to add, 2 to change, 3 to destroy.'
  const text = 'password = (sensitive value)\r\n```\n</details>\n' + summary
  const first = await render(text)
  assert.ok(first.includes('    password = (sensitive value)\n    ```\n    </details>'))
  assert.ok(first.includes(summary) && first.indexOf(summary) < first.indexOf('<details>'))
  const bot = { login: 'github-actions[bot]', type: 'Bot' }
  const noise = [{ id: 1, user: { type: 'User' }, body: '<!-- terraform-plan -->' },
    { id: 2, user: { ...bot, login: 'another[bot]' }, body: '<!-- terraform-plan -->' }]
  const created = await run(first, noise)
  assert.equal(created.length, 1)
  assert.equal(created[0].issue_number, 9)
  assert.ok(created[0].body.includes('Base `' + base.sha + '`'))
  assert.ok(created[0].body.includes('Head `' + head.sha + '`'))
  assert.ok(created[0].body.includes('Planned merge `' + context.sha + '`'))
  const comments = [...noise, { id: 101, user: bot, body: created[0].body }]
  const large = await render('x' + '🌍'.repeat(30000) + '\n' + summary)
  const updated = await run(large, comments)
  assert.equal(updated.length, 1)
  assert.equal(updated[0].comment_id, 101)
  const { body } = updated[0]
  assert.ok(Buffer.byteLength(body) < 65536 && !body.includes('\uFFFD'))
  assert.match(body, /Plan: 1 to add, 2 to change, 3 to destroy\.[\s\S]*truncated[\s\S]*<details>/)
  assert.ok(body.endsWith('</details>') && body.includes('/actions/runs/123/attempts/1)'))
  assert.match(await render('No changes. Everything matches.'), /^\*\*No changes\.\*\*/)
  const moved = { sha: 'd'.repeat(40) }
  const movedBase = { base: { ...base, ...moved } }
  for (const prior of [noise, comments]) {
    await assert.rejects(run(first, prior, { head: moved }), /Stale/)
    await assert.rejects(run(first, prior, movedBase), /Stale/)
  }
  await assert.rejects(run('', comments, { base: { ...base, ref: 'other' } }, 'skipped'), /Stale/)
  for (const result of ['failure', 'skipped']) {
    // A moved base matters for retirement, never for an unrelated no-op.
    assert.deepEqual(await run('', noise, movedBase, result, 0), [])
    await assert.rejects(run('', comments, movedBase, result), /Stale/)
    const [retired] = await run(first, comments, {}, result)
    assert.equal(retired.comment_id, 101)
    assert.ok(!retired.body.includes(summary) && retired.body.includes('No plan available'))
  }
  await assert.rejects(run('', comments), /withheld/)
  console.log('PASS: sticky Terraform plan, masking, truncation, retry link, retirement and revision guards')
}
test().catch(error => { console.error(error); process.exitCode = 1 })
JS
    else
        have yq || required yq "Terraform plan comment checks" || fail=1
        have node || required node "Terraform plan comment checks" || fail=1
    fi
    # A push to main must NOT be scoped by an incremental before..after range.
    # GitHub keeps one pending run per concurrency group, so while an apply is
    # in flight a later unrelated push replaces the pending Terraform push; a
    # before..after comparison then steps over the replaced commit, reports
    # "unchanged", and leaves a merged Terraform change unapplied behind a green
    # required check. Pull requests and merge groups compare endpoints and keep
    # their scoping — this asserts only that `push` reconciles.
    ! grep -q "github.event_name == 'push' && github.event.before" "$tf_workflow" ||
        err "$tf_workflow scopes pushes by github.event.before — concurrency replacement can then drop a merged Terraform change with terraform-verify still green"
    if have python3; then
        python3 - "$tf_workflow" <<'PY' || err "the Terraform change detector does not reconcile unconditionally on push (see stderr)"
import sys, pathlib, re

text = pathlib.Path(sys.argv[1]).read_text()
match = re.search(r"^\s+BASE_SHA:.*?(?=^\s+HEAD_SHA:)", text, re.M | re.S)
if not match:
    print("  no BASE_SHA expression found in the change-detection job", file=sys.stderr)
    sys.exit(1)
if "push" in match.group(0):
    print(
        "  BASE_SHA derives a range for `push`; main must reconcile instead "
        "(an incremental range can be stepped over by concurrency replacement)",
        file=sys.stderr,
    )
    sys.exit(1)
PY
    fi
    # A required context with no job to emit it never reports, and a check that
    # never reports blocks the merge forever. Assert the ruleset and the
    # workflow agree, in BOTH directions.
    grep -q '"context": "terraform-verify"' '.github/Branch Protection Ruleset - Protect Main.json' ||
        err "ruleset does not require terraform-verify (include_terraform=true)"
    # The job that runs `terraform apply` needs a budget that covers init + plan
    # + apply + converge, each able to spend its full lock timeout first. A
    # timeout firing mid-apply strands half-created resources, which is the
    # failure `cancel-in-progress: false` exists to prevent — so the apply job
    # must not sit on the same short budget as the validate-only jobs.
    if have python3; then
        python3 - "$tf_workflow" <<'PY' || err "the Terraform apply job's timeout is too short to be safe (see stderr)"
import sys, pathlib, re

text = pathlib.Path(sys.argv[1]).read_text()
jobs = re.split(r"^(?=  [A-Za-z0-9_-]+:$)", text, flags=re.M)
for job in jobs:
    if "terraform apply" not in job and "terraform:ci:apply" not in job:
        continue
    found = re.search(r"^\s+timeout-minutes:\s*(\d+)", job, re.M)
    if not found:
        print("  the apply job has no timeout-minutes at all", file=sys.stderr)
        sys.exit(1)
    minutes = int(found.group(1))
    if minutes < 30:
        print(
            f"  the apply job's timeout-minutes is {minutes}; a timeout during "
            "`terraform apply` strands half-created resources",
            file=sys.stderr,
        )
        sys.exit(1)
    sys.exit(0)
print("  no job running `terraform apply` was found", file=sys.stderr)
sys.exit(1)
PY
    fi
    # Every doc that tells a consumer WHEN to import the ruleset must name
    # terraform.yml as a prerequisite. Importing a required check before its
    # workflow is on main wedges the repo, and the instruction is the only thing
    # standing between a consumer and that state.
    # Anchored to the import INSTRUCTION, not the file: both docs mention
    # terraform.yml elsewhere (a table row, a workflow list), so a
    # whole-file grep passes even with the prerequisite removed.
    # NOTE the `|| err` on THIS line: a heredoc body begins at the next newline,
    # so an `err` continued onto the following line is swallowed into the script
    # as its first line — python then dies on a syntax error and the check
    # silently stops testing anything.
    python3 - docs/architecture/branch-protection.md docs/CHECKLIST.md <<'PY' || err "a ruleset-import doc does not name terraform.yml as a prerequisite — importing a required check before its workflow exists wedges every PR (see stderr)"
import sys, pathlib, re

problems = []
for path in sys.argv[1:]:
    text = pathlib.Path(path).read_text()
    if "terraform-verify" not in text:
        problems.append(f"{path}: never mentions the required terraform-verify check")
        continue
    # Paragraph-scoped, NOT sentence-scoped: splitting prose on "." cuts
    # `build.yml` into `build.` + `yml`, which silently truncates the very
    # sentence being checked. Paragraphs are delimited by blank lines, which
    # filenames cannot break.
    paragraphs = [re.sub(r"\s+", " ", p) for p in re.split(r"\n\s*\n", text)]
    instructions = [
        p for p in paragraphs
        if re.search(r"\bimport\b", p, re.I) and re.search(r"\bon\b\s*`?main`?", p)
    ]
    if not instructions:
        problems.append(f"{path}: no ruleset-import prerequisite paragraph found")
        continue
    if not any("terraform.yml" in p for p in instructions):
        problems.append(
            f"{path}: the import prerequisite does not name terraform.yml -> "
            + instructions[0].strip()[:150]
        )
for problem in problems:
    print(f"  {problem}", file=sys.stderr)
sys.exit(1 if problems else 0)
PY
    grep -q 'terraform-changed.sh' "$tf_workflow" ||
        err "$tf_workflow does not run the change detector — it would do real work on every unrelated PR"
    for changed_script in scripts/terraform-changed.sh scripts/test-terraform-changed.sh; do
        [ -f "$changed_script" ] || err "$changed_script missing (include_terraform=true)"
        [ -x "$changed_script" ] || err "$changed_script is not executable"
    done
    run_quiet tf-changed ./scripts/test-terraform-changed.sh ||
        err "scripts/test-terraform-changed.sh fails its own change-detection checks"
    grep -q 'test-terraform-changed.sh' scripts/test-tasks.sh ||
        err "test-tasks.sh does not run the change-detection regression"
    # Applying a re-plan instead of the reviewed one, or disabling state
    # locking, are the two ways this workflow could damage infrastructure
    # quietly. Checked with comments stripped and across line continuations —
    # a naive grep matches the prose warning ABOUT -lock=false, and misses an
    # apply command wrapped over several lines.
    python3 - "$tf_workflow" <<'PY' || err "the Terraform workflow's apply path is unsafe (see stderr)"
import sys, pathlib, re

raw = pathlib.Path(sys.argv[1]).read_text()
code = "\n".join(re.sub(r"(^|\s)#.*$", "", line) for line in raw.splitlines())
# Join backslash continuations so a wrapped command reads as one line.
code = re.sub(r"\\\n\s*", " ", code)

problems = []
# The credentialed job must stay out of merge_group. A maintainer queuing a
# FORK pr fires merge_group, where the `pull_request` fork guard does not
# apply — dropping this predicate hands R2/provider secrets to fork-authored
# configuration, and the first sign would be a merge-queue run that already had
# them. Cheap to assert, catastrophic to lose silently.
plan_apply = re.search(
    r"^  terraform-plan-apply:\n(.*?)(?=^  \w|\Z)", code, re.M | re.S
)
if not plan_apply:
    problems.append("has no terraform-plan-apply job")
elif "github.event_name != 'merge_group'" not in plan_apply.group(1):
    problems.append(
        "terraform-plan-apply no longer excludes merge_group — a queued fork PR "
        "would run credentialed Terraform outside the fork trust boundary"
    )
if "-lock=false" in code:
    problems.append("uses -lock=false — a concurrent state write corrupts state")
if "-lock-timeout" not in code:
    problems.append("does not bound state-lock waits with -lock-timeout")
# A real CLI invocation: the word `terraform`, then flags, then the `apply`
# subcommand. `\bterraform\b.*\bapply\b` would also match job names such as
# `terraform-plan-apply`, since a hyphen is a word boundary.
invocation = re.compile(r"(?:^|\s)terraform\s+(?:-\S+\s+)*apply(?:\s|$)")
# A `name:` key is a human label ("- name: terraform apply"), not a command.
label = re.compile(r"^\s*-?\s*name:")
applies = [
    ln for ln in code.splitlines() if invocation.search(ln) and not label.match(ln)
]
if not applies:
    problems.append("has no terraform apply command at all")
for ln in applies:
    if "$TF_PLAN_DIR/tfplan" not in ln:
        problems.append(
            f"applies without the saved plan file, so it would apply an "
            f"unreviewed re-plan: {ln.strip()}"
        )
for problem in problems:
    print(f"  {problem}", file=sys.stderr)
sys.exit(1 if problems else 0)
PY
    # The TFLint pin SPECIFICALLY. "Some manager matched something in this file"
    # proves nothing: the shell-variable manager already extracts
    # SHELLCHECK_VERSION= from this same action, so a first-match check passes
    # even with the composite-action manager deleted.
    python3 - <<'PY' || err "the tflint_version pin is not extractable by any customManager in the rendered renovate.json"
import json, re, sys, pathlib
want = "terraform-linters/tflint"
cfg = json.loads(pathlib.Path("renovate.json").read_text())
action = pathlib.Path(".github/actions/setup/action.yml").read_text()
for m in cfg.get("customManagers", []):
    pats = [re.compile(p.strip("/")) for p in m.get("managerFilePatterns", [])]
    if not any(p.search(".github/actions/setup/action.yml") for p in pats):
        continue
    for s in m.get("matchStrings", []):
        for found in re.finditer(s.replace("(?<", "(?P<"), action):
            if found.group("depName") != want:
                continue
            # Match the SHAPE, not the pinned value — asserting the literal
            # version would turn every Renovate bump PR into a red CI run.
            if re.fullmatch(r"v?\d+\.\d+\.\d+", found.group("currentValue")):
                sys.exit(0)
sys.exit(1)
PY
else
    [ ! -f .tflint.hcl ] || err ".tflint.hcl rendered but include_terraform=false"
    ! grep -q 'setup-tflint' .github/actions/setup/action.yml || err "setup-tflint provisioned but include_terraform=false"
    ! grep -q 'tflint' Brewfile || err "Brewfile installs tflint but include_terraform=false"
    # The reverse direction, and the more dangerous one: a required check whose
    # workflow was never rendered can never report, and a required check that
    # never reports wedges every PR in the repo.
    ! grep -q '"context": "terraform-verify"' '.github/Branch Protection Ruleset - Protect Main.json' ||
        err "ruleset requires terraform-verify but this profile has no Terraform workflow — every PR would wedge"
    [ ! -e .github/workflows/terraform.yml ] || err "terraform.yml rendered but include_terraform=false"
fi

# ── 9h2. The devcontainer-verify wedge guard ─────────────────────────
# Same failure mode as the Terraform guard above, for the other workflow
# promoted to a required status check (#1157): a filtered or non-reporting
# workflow blocks the merge forever.
dc_workflow=".github/workflows/devcontainer-build.yml"
if [ -d .devcontainer ]; then
    [ -f "$dc_workflow" ] || err "$dc_workflow missing (devcontainer=true)"
    python3 - "$dc_workflow" "$repo_root/$dc_workflow" <<'PY' || err "the devcontainer workflow violates its required structural invariants (see stderr)"
import sys, pathlib, re

cleanup_step = "      - name: Free up runner disk space"
assertion_step = "      - name: Assert bot-autonomy fail-closed policy in a running bot container"
cleanup_fields = (
    ("GitHub-hosted runner condition", "        if: runner.environment == 'github-hosted'"),
    ("run block", "        run: |"),
    ("established SDK cleanup", "          sudo rm -rf /usr/local/lib/android /usr/share/dotnet /opt/ghc /usr/share/swift"),
    ("established image prune", "          sudo docker image prune --all --force || true"),
    ("post-cleanup disk report", "          df -h /"),
)


def active_line(text, line):
    """Match one active YAML line at its required indentation."""
    return re.search(rf"^{re.escape(line)}$", text, re.M)


def cleanup_guard_problems(assert_job, prefix):
    """Validate the active cleanup step and its ordering within the assertion job."""
    found = []
    cleanup = active_line(assert_job, cleanup_step)
    assertion = active_line(assert_job, assertion_step)
    if not cleanup:
        found.append(prefix + "devcontainer-assert-bot does not reclaim runner disk before its possible rebuild")
    if not assertion:
        found.append(prefix + "devcontainer-assert-bot has no running-container assertion step")
    if not cleanup or not assertion:
        return found
    if cleanup.start() >= assertion.start():
        found.append(prefix + "devcontainer-assert-bot reclaims disk after the assertion rebuild starts")
        return found

    cleanup_block = assert_job[cleanup.start():assertion.start()]
    for label, line in cleanup_fields:
        if not active_line(cleanup_block, line):
            found.append(prefix + f"devcontainer-assert-bot disk reclamation has no active, correctly indented {label}")
    return found


problems = []
for workflow in map(pathlib.Path, sys.argv[1:]):
    text = workflow.read_text()
    head = text.split("\njobs:", 1)[0]
    prefix = f"{workflow}: "
    if re.search(r"^\s+paths(-ignore)?:", head, re.M):
        problems.append(prefix + "the `on:` block has a paths filter — a required check that never reports blocks the merge")
    for trigger in ("push:", "pull_request:", "merge_group:"):
        if not re.search(r"^\s+%s" % re.escape(trigger), head, re.M):
            problems.append(prefix + f"the `on:` block is missing the {trigger[:-1]} trigger")
    jobs = re.split(r"^(?=  [A-Za-z0-9_-]+:$)", text, flags=re.M)
    verify_job = next((j for j in jobs if j.startswith("  devcontainer-verify:")), None)
    if not verify_job:
        problems.append(prefix + "has no devcontainer-verify aggregate job")
    elif not re.search(r"^\s+if:\s*always\(\)", verify_job, re.M):
        problems.append(prefix + "devcontainer-verify has no `if: always()` — it would not report when a leaf job is skipped")
    merge_group_job = next((j for j in jobs if j.startswith("  build-merge-group:")), None)
    if not merge_group_job:
        problems.append(prefix + "has no build-merge-group job — merge_group would run the credentialed build job instead")
    elif "packages:" in merge_group_job:
        problems.append(prefix + "build-merge-group declares a `packages:` permission — it must hold none at all")
    elif "docker/login-action" in merge_group_job:
        problems.append(prefix + "build-merge-group has a docker/login-action step — merge_group must never authenticate")
    assert_job = next((j for j in jobs if j.startswith("  devcontainer-assert-bot:")), None)
    if not assert_job:
        problems.append(prefix + "has no devcontainer-assert-bot job")
        continue
    workflow_cleanup_problems = cleanup_guard_problems(assert_job, prefix)
    problems.extend(workflow_cleanup_problems)
    if not workflow_cleanup_problems:
        cleanup = active_line(assert_job, cleanup_step)
        assertion = active_line(assert_job, assertion_step)
        cleanup_block = assert_job[cleanup.start():assertion.start()]
        for label, line in cleanup_fields:
            commented_block = cleanup_block.replace(line, "# " + line, 1)
            commented_job = assert_job[:cleanup.start()] + commented_block + assert_job[assertion.start():]
            expected = prefix + f"devcontainer-assert-bot disk reclamation has no active, correctly indented {label}"
            if expected not in cleanup_guard_problems(commented_job, prefix):
                problems.append(prefix + f"commented-out {label} fixture incorrectly satisfies the structural guard")
for problem in problems:
    print(f"  {problem}", file=sys.stderr)
sys.exit(1 if problems else 0)
PY
    grep -q '"context": "devcontainer-verify"' '.github/Branch Protection Ruleset - Protect Main.json' ||
        err "ruleset does not require devcontainer-verify (devcontainer=true)"
else
    [ ! -e "$dc_workflow" ] || err "devcontainer-build.yml rendered but devcontainer=false"
    ! grep -q '"context": "devcontainer-verify"' '.github/Branch Protection Ruleset - Protect Main.json' ||
        err "ruleset requires devcontainer-verify but this profile has no devcontainer workflow — every PR would wedge"
fi

# ── Multicore routing and profile-specific documentation ──────────
if [ -f prettier.config.cjs ]; then # use_node profiles (web-astro / web-app)
    python3 - <<'PYMULTICORE' || err "build-test multicore routing missing"
import pathlib
import re
text = pathlib.Path(".github/workflows/build.yml").read_text()
job = re.search(r"^  build-test:\n(.*?)(?=^  [A-Za-z_][\w-]*:|\Z)", text, re.M | re.S)
assert job, "missing build-test job"
assert "runs-on: ${{ fromJSON(vars.MULTICORE_RUNS_ON || vars.CI_RUNS_ON || '" in job[1]
PYMULTICORE
fi
python3 - <<'PYMULTICOREDOC' || err "multicore documentation does not match the profile"
import pathlib
import re

text = pathlib.Path("docs/architecture/ci-cd.md").read_text()
row = re.search(r"^\| multicore \|.*$", text, re.M)
note = re.search(r"\*\*Public update note:\*\*(.*?)(?=\n\n|\Z)", text, re.S)
assert row, "missing multicore row"
assert note, "missing Public update note"
assert "re-run `task setup:github`" in note[1], "missing public setup instruction"
assert "\n`task status` reports the missing override." in note[1], "missing newline before public override status"
for section in (row[0], note[1]):
    assert ("`build-test`" in section) == pathlib.Path("prettier.config.cjs").is_file(), "build-test documentation does not match the profile"
PYMULTICOREDOC

# ── 9i. The task tier boundary: port-free vs. port-binding ──────────
# `check`/`build`/`test`/`verify` must never bind a port — that is what lets N
# agents in N worktrees run the definition-of-done gate concurrently. `test:e2e`
# serves the app, so it belongs in `ci` and the blocking `e2e` CI job ONLY.
# Reachability is probed with `task --dry` (not grep): a task can be defined and
# unreachable, or reached transitively through an aggregate, and only the dry
# run tells the two apart.
if [ -f prettier.config.cjs ]; then # use_node profiles (web-astro / web-app)
    [ -x scripts/e2e-run.sh ] || err "scripts/e2e-run.sh missing or not executable (use_node profile)"
    # The skip is ONLY for a missing Playwright config. Widening it to swallow
    # the unconfigured env guard would turn a fail-closed security control into
    # a silent pass in `task ci` and the blocking `e2e` check.
    grep -q 'playwright.config' scripts/e2e-run.sh ||
        err "e2e-run.sh does not gate its skip on a missing playwright.config.*"
    grep -q './scripts/e2e-env-guard.sh' scripts/e2e-run.sh ||
        err "e2e-run.sh does not run the fail-closed e2e env guard"
    # Local `task ci` must be able to actually run the suite on a clean checkout,
    # like the CI job does — but never by installing OS packages via sudo.
    grep -q 'playwright install' scripts/e2e-run.sh ||
        err "e2e-run.sh does not install Playwright browsers — local ci would fail where CI passes"
    ! grep -q 'playwright install .*--with-deps' scripts/e2e-run.sh ||
        err "e2e-run.sh installs OS deps (--with-deps needs sudo); CI uses install-deps on hosted runners only, separate from its idempotent install"
    # The devcontainer bakes chromium into a root-owned PLAYWRIGHT_BROWSERS_PATH
    # (o+rx, not writable), so an unconditional install EACCESes there before a
    # single test runs — in the environment agents actually use.
    grep -q 'PLAYWRIGHT_BROWSERS_PATH' scripts/e2e-run.sh ||
        err "e2e-run.sh installs browsers unconditionally — it would fail on the devcontainer's read-only, image-owned browser cache"
    # a11y is a SEPARATE non-blocking tier. An unfiltered `playwright test` here
    # sweeps the shipped tests/a11y.spec.ts (@a11y) into the BLOCKING e2e check,
    # promoting a11y to a required gate that the workflow and docs both say it
    # is not.
    if [ -f tests/a11y.spec.ts ]; then
        grep -q -- '--grep-invert @a11y' scripts/e2e-run.sh ||
            err "e2e-run.sh does not exclude @a11y — the blocking e2e check would gate on the non-blocking a11y specs"
        # docs/CHECKLIST.md tells consumers to add a playwright.config.* just to
        # enable the a11y job. At that point a11y.spec.ts is the ONLY spec, the
        # filter above removes it, and a bare `playwright test` errors on "no
        # tests found" — wedging the blocking e2e check for following the docs.
        grep -q -- '--pass-with-no-tests' scripts/e2e-run.sh ||
            err "e2e-run.sh filters out @a11y without --pass-with-no-tests — an a11y-only repo would fail the blocking e2e check"
    fi
    run_quiet e2e-skip ./scripts/e2e-run.sh ||
        err "e2e-run.sh does not skip cleanly on a fresh render (no playwright.config.*)"
    # A config with the guard still unconfigured must FAIL, not skip.
    touch playwright.config.ts
    if ./scripts/e2e-run.sh >"$job_tmp/e2e-guard-negative.log" 2>&1; then
        dump_log e2e-guard-negative
        err "e2e-run.sh passed with an unconfigured e2e-env-guard.sh — the guard must fail closed"
    fi
    rm -f playwright.config.ts
    if have task; then
        for tier in ci verify check test; do
            check_task_tier "$tier" || fail=1
        done
    else
        required task "task tier reachability" || fail=1
    fi
    # The blocking e2e CI job must exist AND be rolled up by the `verify`
    # aggregate — a job absent from needs/verify-ci-results.sh reports but gates
    # nothing, which is the dead-end state this replaced.
    grep -qE '^  e2e:' .github/workflows/build.yml || err "build.yml has no e2e job (use_node profile)"
    # Comma-delimited match, NOT `\be2e\b`: `\b` is a GNU extension, and in a
    # POSIX ERE (macOS/BSD grep) it degrades to a literal `b`, so the assertion
    # would fail on a correct workflow on every Mac — and test:template is a
    # documented local gate there.
    grep -qE '^    needs: \[([^]]*, )?e2e[],]' .github/workflows/build.yml ||
        err "build.yml's verify aggregate does not need the e2e job — it would not gate merges"
    grep -q '"e2e=\${E2E_RESULT}"' .github/workflows/build.yml ||
        err "build.yml's verify aggregate does not assert the e2e job result"
    # The job runs the WHOLE suite, and the documented convention is
    # multi-browser + mobile projects — installing only chromium would fail this
    # BLOCKING check on any config declaring firefox/webkit projects. Scoped to
    # the e2e job's own block: the non-blocking a11y job legitimately installs
    # just chromium, so a whole-file grep would report the wrong job.
    e2e_job="$(awk '/^  e2e:$/{f=1} f&&/^  [a-z][a-z0-9-]*:$/&&!/^  e2e:$/{f=0} f' \
        .github/workflows/build.yml)"
    [ -n "$e2e_job" ] || err "could not isolate the e2e job block in build.yml"
    grep -q '^## CI browser caches and uncached lint state$' docs/architecture/ci-cd.md ||
        err "browser cache docs missing from Node profile"
    # Execute the rendered version reader against two lockfile versions and the
    # refusal body itself; inspect the YAML conditions that select those steps.
    if have yq && have node; then
        python3 - <<'PYTEST' || err "rendered browser cache contract failed"
import json
import os
import pathlib
import subprocess
import tempfile


def read_yaml(path):
    return json.loads(subprocess.check_output(["yq", "-o=json", ".", path]))


action = read_yaml(".github/actions/setup/action.yml")
steps = action["runs"]["steps"]
refusal = next(s for s in steps if s.get("name") == "Reject unsafe browser cache configuration")
assert refusal["if"] == "inputs.browsers == 'true' && inputs.cache != 'true'"
assert subprocess.run(["bash", "-eo", "pipefail", "-c", refusal["run"]],
                      capture_output=True).returncode != 0
reader = next(s for s in steps if s.get("id") == "playwright-version")
cache = next(s for s in steps if s.get("id") == "browsers-cache")
assert cache["if"] == "inputs.browsers == 'true' && steps.playwright-version.outputs.cacheable == 'true' && runner.environment == 'github-hosted'"
assert cache["with"]["path"] == "~/.cache/ms-playwright"
key = cache["with"]["key"]
for component in ("runner.os", "runner.arch", "steps.playwright-version.outputs.platform", "steps.playwright-version.outputs.version", "inputs.browser-set"):
    assert "${{ " + component + " }}" in key
assert action["inputs"]["browsers"]["default"] == "false"
with tempfile.TemporaryDirectory() as tmp:
    tmp = pathlib.Path(tmp)
    keys = []
    release = tmp / "os-release"
    release.write_text('ID=ubuntu\nVERSION_ID="22.04"\n')
    # Bind the host-file read to a fixture so both distro identities are tested
    # even on a macOS test host; the rendered reader logic runs unchanged.
    assert "'/etc/os-release'" in reader["run"]
    reader_run = reader["run"].replace("'/etc/os-release'", repr(str(release)))
    cli = tmp / "node_modules/.bin/playwright"
    cli.parent.mkdir(parents=True)
    # A valid workspace lock may contain several versions. The executable the
    # job invokes, rather than unrelated lock entries, determines cache identity.
    (tmp / "pnpm-lock.yaml").write_text("packages:\n  playwright@1.56.0:\n  playwright@1.57.0:\n")
    for version in ("1.56.0", "1.57.0"):
        cli.write_text("#!/bin/sh\necho 'Version " + version + "'\n")
        cli.chmod(0o755)
        output = tmp / "output"
        output.write_text("")
        env = dict(os.environ, BROWSER_SET="all", GITHUB_OUTPUT=str(output))
        env.pop("PLAYWRIGHT_BROWSERS_PATH", None)
        env.pop("XDG_CACHE_HOME", None)
        subprocess.run(["bash", "-eo", "pipefail", "-c", reader_run], cwd=tmp, env=env, check=True)
        values = dict(line.split("=", 1) for line in output.read_text().splitlines())
        assert values == {"version": version, "platform": "ubuntu-22.04", "cacheable": "true"}
        keys.append(key.replace("${{ steps.playwright-version.outputs.version }}", version))
    assert keys[0] != keys[1]
    # Either nonempty override makes the fixed cache path unusable. The action
    # must skip restore/save, leaving the idempotent install to populate it.
    for overrides in ({"PLAYWRIGHT_BROWSERS_PATH": "0"},
                      {"XDG_CACHE_HOME": str(tmp / "xdg")},
                      {"PLAYWRIGHT_BROWSERS_PATH": str(tmp / "browsers"), "XDG_CACHE_HOME": str(tmp / "xdg")}):
        output.write_text("")
        skipped = subprocess.run(["bash", "-eo", "pipefail", "-c", reader_run], cwd=tmp,
                                 env=dict(env, **overrides), check=True, capture_output=True, text=True)
        assert output.read_text() == "cacheable=false\n"
        assert skipped.stderr.count("::notice::") == 1
        assert next(iter(overrides)) in skipped.stderr
    output.write_text("")
    subprocess.run(["bash", "-eo", "pipefail", "-c", reader_run], cwd=tmp,
                   env=dict(env, PLAYWRIGHT_BROWSERS_PATH="", XDG_CACHE_HOME=""), check=True)
    assert "cacheable=true\n" in output.read_text()
    release.write_text('ID=ubuntu\nVERSION_ID="24.04"\n')
    output.write_text("")
    subprocess.run(["bash", "-eo", "pipefail", "-c", reader_run], cwd=tmp, env=env, check=True)
    values = dict(line.split("=", 1) for line in output.read_text().splitlines())
    assert values["platform"] == "ubuntu-24.04"
    assert key.replace("${{ steps.playwright-version.outputs.platform }}", "ubuntu-22.04") != key.replace("${{ steps.playwright-version.outputs.platform }}", values["platform"])
    release.unlink()
    output.write_text("")
    skipped = subprocess.run(["bash", "-eo", "pipefail", "-c", reader_run], cwd=tmp, env=env,
                             check=True, capture_output=True, text=True)
    assert output.read_text() == "cacheable=false\n"
    assert skipped.stderr.count("::notice::") == 1 and "/etc/os-release" in skipped.stderr
    release.write_text('ID=ubuntu\nVERSION_ID="24.04"\n')
    for cli_body in ("#!/bin/sh\nexit 1\n", "#!/bin/sh\necho unknown\n"):
        cli.write_text(cli_body)
        output.write_text("")
        skipped = subprocess.run(["bash", "-eo", "pipefail", "-c", reader_run], cwd=tmp, env=env,
                                 check=True, capture_output=True, text=True)
        assert output.read_text() == "cacheable=false\n"
        assert skipped.stderr.count("::notice::") == 1 and "CLI version" in skipped.stderr
    cli.unlink()
    output.write_text("")
    skipped = subprocess.run(["bash", "-eo", "pipefail", "-c", reader_run], cwd=tmp, env=env,
                             check=True, capture_output=True, text=True)
    assert output.read_text() == "cacheable=false\n"
    assert skipped.stderr.count("::notice::") == 1 and "CLI version" in skipped.stderr
workflow = read_yaml(".github/workflows/build.yml")
if read_yaml(".copier-answers.yml")["use_skills_sync"]:
    sync_workflow = pathlib.Path(".github/workflows/sync-harmon-devkit.yml")
    assert sync_workflow.exists(), "skills-sync workflow missing from Node + skills-sync profile"
    sync_steps = read_yaml(str(sync_workflow))["jobs"]["sync"]["steps"]
    sync_setup = next(s for s in sync_steps if s.get("uses") == "./.github/actions/setup")
    assert sync_setup["with"]["cache"] == "false", "privileged sync job must not restore pnpm cache"
for job, browser_set in (("e2e", "all"), ("a11y", "chromium")):
    assert job in workflow["jobs"], f"missing required browser job: {job}"
    job_steps = workflow["jobs"][job]["steps"]
    setup = next(s for s in job_steps if s.get("id") == "setup")
    assert setup["with"]["browser-set"] == browser_set
    assert setup["with"]["browsers"] == "${{ steps.pw.outputs.present == 'true' }}"
    download = next(s for s in job_steps if s.get("name", "").startswith("Download Playwright"))
    assert download["if"] == "steps.pw.outputs.present == 'true'"
    deps = next(s for s in job_steps if s.get("name", "").startswith("Install Playwright system"))
    assert "runner.environment == 'github-hosted'" in deps["if"]
    assert "cache-hit" not in deps["if"]
    assert deps["run"] == "pnpm exec playwright install-deps" + (" chromium" if browser_set == "chromium" else "")

PYTEST
    else
        required yq "rendered browser cache contract" || fail=1
        required node "rendered browser cache contract" || fail=1
    fi
    grep -q 'playwright install' <<<"$e2e_job" ||
        err "the e2e job never installs Playwright browsers"
    ! grep -qE 'playwright install .*(chromium|firefox|webkit)' <<<"$e2e_job" ||
        err "the e2e job installs a single Playwright browser but runs the full suite"

else
    ! grep -q '^## CI browser caches and uncached lint state$' docs/architecture/ci-cd.md ||
        err "browser cache docs rendered for a non-Node profile"
    [ ! -e scripts/e2e-run.sh ] || err "e2e-run.sh rendered for a non-node profile"
    ! grep -qE '^  e2e:' .github/workflows/build.yml || err "build.yml has an e2e job on a non-node profile"
fi

# ── 9j. codegen refreshes types in `verify`, never in `check` ───────
# Generated Convex types must be current before tsc reads them; a stale
# convex/_generated/ fails typecheck with errors that point nowhere near the
# schema edit that caused them — so `verify` regenerates first.
#
# But codegen WRITES, and `check`/`lint:typescript` are read-only gates the
# pre-commit hooks invoke directly. Reaching codegen from there would rewrite the
# tree after the index was built, and would let CI (which runs `check`) refresh a
# stale committed convex/_generated/ into passing instead of failing on it. Both
# directions are asserted.
if grep -Eq '^project_type:[[:space:]]+web-app$' .copier-answers.yml; then
    [ -x scripts/codegen.sh ] || err "scripts/codegen.sh missing or not executable (project_type=web-app)"
    run_quiet codegen-skip ./scripts/codegen.sh ||
        err "codegen.sh does not skip cleanly on a fresh render (no app/deps yet)"
    run_quiet codegen-guard-skip ./scripts/codegen.sh --guard ||
        err "codegen.sh --guard does not skip cleanly on a fresh render (no app/deps yet)"
    grep -q 'convex codegen' scripts/codegen.sh || err "codegen.sh does not run Convex codegen"
    if have task; then
        # `verify` must GUARD (fail on stale), not silently regenerate: `ci`
        # delegates to `verify`, so a self-healing verify would green-light a
        # local `ci` that CI then fails — `ci` would stop being a mirror.
        grep -qF -- 'scripts/codegen.sh --guard' \
            <<<"$(task --color=false --dry verify 2>&1 || true)" ||
            err "task verify does not reach guard:codegen — stale generated types would pass locally and fail in CI"
        for readonly_gate in check lint:typescript; do
            ! grep -qF -- 'scripts/codegen.sh' \
                <<<"$(task --color=false --dry "$readonly_gate" 2>&1 || true)" ||
                err "task ${readonly_gate} reaches codegen — a read-only gate (and the pre-commit hook) must never write, and CI must typecheck what was committed"
        done
    else
        required task "codegen reachability" || fail=1
    fi
    # CI must run the guard in its isolated, uncached job. Slice jobs so a
    # step elsewhere (or a comment) cannot satisfy the codegen assertions.
    codegen_job="$(awk '/^  codegen-guard:[[:space:]]*$/ { on = 1; next } on && /^  [^ #]/ { exit } on' .github/workflows/build.yml)"
    check_job="$(awk '/^  check:[[:space:]]*$/ { on = 1; next } on && /^  [^ #]/ { exit } on' .github/workflows/build.yml)"
    grep -Eq '^[[:space:]]+cache:[[:space:]]+"false"[[:space:]]*$' <<<"$codegen_job" ||
        err "build.yml codegen-guard job does not disable the shared cache"
    grep -Eq '^[[:space:]]*(-[[:space:]]+)?run:[[:space:]]+task guard:codegen[[:space:]]*$' <<<"$codegen_job" ||
        err "build.yml codegen-guard job never runs guard:codegen"
    grep -F "CONVEX_DEPLOY_KEY: \${{ github.event_name != 'merge_group' && secrets.CONVEX_DEPLOY_KEY || '' }}" <<<"$codegen_job" |
        grep -E '^[[:space:]]+CONVEX_DEPLOY_KEY:' >/dev/null ||
        err "build.yml codegen-guard job does not gate CONVEX_DEPLOY_KEY off merge_group"
    ! grep -qF 'CONVEX_DEPLOY_KEY: ${{ secrets.CONVEX_DEPLOY_KEY }}' <<<"$codegen_job" ||
        err "build.yml codegen-guard job passes CONVEX_DEPLOY_KEY without excluding merge_group"
    ! grep -qF 'CONVEX_DEPLOY_KEY' <<<"$check_job" ||
        err "build.yml check job must not contain CONVEX_DEPLOY_KEY"
    # Exercise codegen.sh with a stub `convex` binary in an isolated git tree:
    #   1. unconfigured (no Convex deployment selector in env, .env.local or
    #      .env, or only empty/commented lines, or a non-selector CONVEX_* var,
    #      or self-hosted URL without admin key, or a higher-precedence empty
    #      override in env / .env.local) -> skips cleanly with the expected
    #      message, exit 0, and never invokes the stub;
    #   2. configured (via CONVEX_DEPLOY_KEY, CONVEX_DEPLOYMENT, or both
    #      CONVEX_SELF_HOSTED_URL + CONVEX_SELF_HOSTED_ADMIN_KEY across env,
    #      .env.local, or .env, including `NAME: value`, spaced
    #      `export KEY = "value" # comment`, and leading UTF-8 BOM) -> invokes
    #      the stub, fails --guard when convex/_generated/ is stale, and passes
    #      once staged.
    codegen_box="$job_tmp/codegen-convex"
    mkdir -p "$codegen_box/scripts" "$codegen_box/convex/_generated" "$codegen_box/node_modules/.bin"
    cp scripts/codegen.sh "$codegen_box/scripts/codegen.sh"
    chmod +x "$codegen_box/scripts/codegen.sh"
    printf '{}\n' >"$codegen_box/package.json"
    printf '// schema\n' >"$codegen_box/convex/schema.ts"
    printf '// committed\n' >"$codegen_box/convex/_generated/api.d.ts"
    cat >"$codegen_box/node_modules/.bin/convex" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
[ "${1:-}" = "codegen" ] || exit 2
echo "ran" >> .convex-stub-ran
printf '// regenerated\n' > convex/_generated/api.d.ts
STUB
    chmod +x "$codegen_box/node_modules/.bin/convex"
    (
        cd "$codegen_box"
        git init -q
        git config user.email "test@example.com"
        git config user.name "Test"
        git config commit.gpgsign false
        git add package.json convex/schema.ts convex/_generated/api.d.ts
        git commit -qm "init"
    )
    unconf_out="$(
        cd "$codegen_box"
        for v in $(compgen -v CONVEX_ || true); do unset "$v"; done
        ./scripts/codegen.sh --guard 2>&1
    )" || err "codegen.sh --guard failed when Convex is present but no deployment is configured: $unconf_out"
    grep -qF 'requires a Convex deployment selector: CONVEX_DEPLOY_KEY, CONVEX_DEPLOYMENT, or CONVEX_SELF_HOSTED_URL + CONVEX_SELF_HOSTED_ADMIN_KEY in the environment, .env.local, or .env' <<<"$unconf_out" ||
        err "codegen.sh did not print the unconfigured-Convex selector skip message (got: $unconf_out)"
    ! grep -qF 'no generators configured yet' <<<"$unconf_out" ||
        err "codegen.sh printed contradictory 'no generators configured yet' after skipping an unconfigured Convex deployment"
    [ ! -e "$codegen_box/.convex-stub-ran" ] ||
        err "codegen.sh ran the convex binary with no deployment configured"
    printf '# CONVEX_DEPLOYMENT=dev:commented\nCONVEX_DEPLOYMENT=\nCONVEX_SELF_HOSTED_URL=\nCONVEX_DEPLOYMENT=""\nCONVEX_DEPLOY_KEY='\'''\''\nexport CONVEX_DEPLOYMENT = # comment only\n' >"$codegen_box/.env.local"
    printf '# CONVEX_DEPLOY_KEY=prod:commented\nCONVEX_DEPLOY_KEY = "" # empty\nCONVEX_DEPLOYMENT = '\'''\''\nCONVEX_DEPLOYMENT: # comment only\n' >"$codegen_box/.env"
    unconf_env_out="$(
        cd "$codegen_box"
        for v in $(compgen -v CONVEX_ || true); do unset "$v"; done
        ./scripts/codegen.sh --guard 2>&1
    )" || err "codegen.sh --guard failed with empty/commented .env.local and .env: $unconf_env_out"
    [ ! -e "$codegen_box/.convex-stub-ran" ] ||
        err "codegen.sh ran the convex binary when .env.local and .env had only empty/commented lines"
    rm -f "$codegen_box/.env.local" "$codegen_box/.env"
    # Non-selector CONVEX_* variable alone must skip (not start a local backend).
    non_sel_out="$(
        cd "$codegen_box"
        for v in $(compgen -v CONVEX_ || true); do unset "$v"; done
        CONVEX_LOCAL_BACKEND_STARTUP_TIMEOUT_SECS=30 ./scripts/codegen.sh --guard 2>&1
    )" || err "codegen.sh --guard failed when only CONVEX_LOCAL_BACKEND_STARTUP_TIMEOUT_SECS was set: $non_sel_out"
    [ ! -e "$codegen_box/.convex-stub-ran" ] ||
        err "codegen.sh ran the convex binary when only a non-selector CONVEX_* variable was set"
    # Self-hosted URL without admin key must skip.
    sh_url_only_out="$(
        cd "$codegen_box"
        for v in $(compgen -v CONVEX_ || true); do unset "$v"; done
        CONVEX_SELF_HOSTED_URL="http://127.0.0.1:3210" ./scripts/codegen.sh --guard 2>&1
    )" || err "codegen.sh --guard failed when only CONVEX_SELF_HOSTED_URL was set without admin key: $sh_url_only_out"
    [ ! -e "$codegen_box/.convex-stub-ran" ] ||
        err "codegen.sh ran the convex binary when CONVEX_SELF_HOSTED_URL was set without CONVEX_SELF_HOSTED_ADMIN_KEY"
    # Precedence: empty CONVEX_DEPLOYMENT= in .env.local overrides non-empty in .env -> skips.
    printf 'CONVEX_DEPLOYMENT=\n' >"$codegen_box/.env.local"
    printf 'CONVEX_DEPLOYMENT=dev:from-dotenv\n' >"$codegen_box/.env"
    prec_file_out="$(
        cd "$codegen_box"
        for v in $(compgen -v CONVEX_ || true); do unset "$v"; done
        ./scripts/codegen.sh --guard 2>&1
    )" || err "codegen.sh --guard failed when .env.local had empty CONVEX_DEPLOYMENT= overriding .env: $prec_file_out"
    [ ! -e "$codegen_box/.convex-stub-ran" ] ||
        err "codegen.sh ran the convex binary when .env.local had empty CONVEX_DEPLOYMENT= overriding .env"
    rm -f "$codegen_box/.env.local" "$codegen_box/.env"
    # Precedence: exported empty CONVEX_DEPLOY_KEY= overrides non-empty .env.local -> skips.
    printf 'CONVEX_DEPLOY_KEY=prod:from-env-local\n' >"$codegen_box/.env.local"
    prec_env_out="$(
        cd "$codegen_box"
        for v in $(compgen -v CONVEX_ || true); do unset "$v"; done
        CONVEX_DEPLOY_KEY="" ./scripts/codegen.sh --guard 2>&1
    )" || err "codegen.sh --guard failed when exported empty CONVEX_DEPLOY_KEY= overrode .env.local: $prec_env_out"
    [ ! -e "$codegen_box/.convex-stub-ran" ] ||
        err "codegen.sh ran the convex binary when exported empty CONVEX_DEPLOY_KEY= overrode .env.local"
    rm -f "$codegen_box/.env.local"
    if (
        cd "$codegen_box"
        for v in $(compgen -v CONVEX_ || true); do unset "$v"; done
        CONVEX_DEPLOY_KEY="prod:stub-key" ./scripts/codegen.sh --guard >"$job_tmp/codegen-stale.log" 2>&1
    ); then
        dump_log codegen-stale
        err "codegen.sh --guard passed with a stale convex/_generated/ when CONVEX_DEPLOY_KEY was set"
    fi
    [ -f "$codegen_box/.convex-stub-ran" ] ||
        err "codegen.sh did not run the convex stub when CONVEX_DEPLOY_KEY was set"
    grep -q 'generated files were STALE' "$job_tmp/codegen-stale.log" ||
        err "codegen.sh --guard failed without reporting stale generated files"
    rm -f "$codegen_box/.convex-stub-ran"
    (cd "$codegen_box" && git add convex/_generated/api.d.ts)
    (
        cd "$codegen_box"
        for v in $(compgen -v CONVEX_ || true); do unset "$v"; done
        CONVEX_DEPLOYMENT="dev:stub-deploy" ./scripts/codegen.sh --guard >"$job_tmp/codegen-clean.log" 2>&1
    ) || {
        dump_log codegen-clean
        err "codegen.sh --guard failed after staging regenerated convex/_generated/ with CONVEX_DEPLOYMENT set"
    }
    [ -f "$codegen_box/.convex-stub-ran" ] ||
        err "codegen.sh did not run the convex stub when CONVEX_DEPLOYMENT was set"
    rm -f "$codegen_box/.convex-stub-ran"
    printf '// stale-self-hosted-env\n' >"$codegen_box/convex/_generated/api.d.ts"
    (cd "$codegen_box" && git add convex/_generated/api.d.ts)
    if (
        cd "$codegen_box"
        for v in $(compgen -v CONVEX_ || true); do unset "$v"; done
        CONVEX_SELF_HOSTED_URL="http://127.0.0.1:3210" CONVEX_SELF_HOSTED_ADMIN_KEY="admin-secret" ./scripts/codegen.sh --guard >"$job_tmp/codegen-selfhosted-env.log" 2>&1
    ); then
        dump_log codegen-selfhosted-env
        err "codegen.sh --guard passed with a stale convex/_generated/ when both CONVEX_SELF_HOSTED_URL and CONVEX_SELF_HOSTED_ADMIN_KEY were set in the environment"
    fi
    [ -f "$codegen_box/.convex-stub-ran" ] ||
        err "codegen.sh did not run the convex stub when both CONVEX_SELF_HOSTED_URL and CONVEX_SELF_HOSTED_ADMIN_KEY were set in the environment"
    rm -f "$codegen_box/.convex-stub-ran"
    for env_case in \
        ".env.local|CONVEX_DEPLOYMENT=dev:from-env-local" \
        ".env.local|CONVEX_DEPLOY_KEY=prod:from-env-local" \
        ".env.local|CONVEX_SELF_HOSTED_URL=http://127.0.0.1:3210"$'\n'"CONVEX_SELF_HOSTED_ADMIN_KEY=admin-secret" \
        ".env|CONVEX_DEPLOYMENT=dev:from-dotenv" \
        ".env|CONVEX_DEPLOY_KEY=prod:from-dotenv" \
        ".env|CONVEX_DEPLOYMENT: dev:example" \
        ".env.local|export CONVEX_DEPLOYMENT = \"dev:example\" # comment" \
        ".env.local|"$'\xef\xbb\xbf'"CONVEX_DEPLOYMENT=\"dev:example\""; do
        target_file="${env_case%%|*}"
        target_line="${env_case#*|}"
        rm -f "$codegen_box/.env.local" "$codegen_box/.env" "$codegen_box/.convex-stub-ran"
        printf '// stale-for-%s\n' "$target_file" >"$codegen_box/convex/_generated/api.d.ts"
        (cd "$codegen_box" && git add convex/_generated/api.d.ts)
        printf '%s\n' "$target_line" >"$codegen_box/$target_file"
        if (
            cd "$codegen_box"
            for v in $(compgen -v CONVEX_ || true); do unset "$v"; done
            ./scripts/codegen.sh --guard >"$job_tmp/codegen-file-stale.log" 2>&1
        ); then
            dump_log codegen-file-stale
            err "codegen.sh --guard passed with a stale convex/_generated/ when $target_file had '$target_line'"
        fi
        [ -f "$codegen_box/.convex-stub-ran" ] ||
            err "codegen.sh did not run the convex stub when $target_file had '$target_line'"
    done
    rm -rf "$codegen_box"
else
    [ ! -e scripts/codegen.sh ] || err "codegen.sh rendered outside project_type=web-app"
    ! grep -qE '^  codegen:' Taskfile.yml || err "codegen task rendered outside project_type=web-app"
fi

# Every `# renovate:` annotation in the rendered composite action must be
# extractable by one of the rendered repo's own customManagers — an annotation
# no manager matches (or one missing depName=) looks fine in review and produces
# NO error from Renovate; the pin just silently never updates. This is the
# generated-repo half of scripts/test-renovate-pins.sh, and it runs for every
# profile because the pins it protects (node-version, tflint_version) are not
# all conditional.
python3 - <<'PY' || err "the rendered composite action has a '# renovate:' pin no customManager can extract (see stderr) — it would never update"
import json, re, sys, pathlib
rel = ".github/actions/setup/action.yml"
text = pathlib.Path(rel).read_text()
cfg = json.loads(pathlib.Path("renovate.json").read_text())
lines = lambda rx: {text[: m.start()].count("\n") + 1 for m in rx.finditer(text)}
seen = set()
for m in cfg.get("customManagers", []):
    if not any(re.search(p.strip("/"), rel) for p in m.get("managerFilePatterns", [])):
        continue
    for s in m.get("matchStrings", []):
        seen |= lines(re.compile(s.replace("(?<", "(?P<")))
missing = sorted(lines(re.compile(r"^\s*#\s*renovate:\s*datasource=", re.M)) - seen)
for line in missing:
    print(f"  {rel}:{line}: {text.splitlines()[line - 1].strip()}", file=sys.stderr)
sys.exit(1 if missing else 0)
PY

# ── 10. No secrets in the rendered tree (gitleaks) ──────────────────
if have gitleaks; then
    gitleaks detect --no-banner --redact --no-git --source . || err "gitleaks findings in rendered output"

    # The BMad installer records content hashes in this one manifest. Exercise
    # the exception with the generic-api-key shape that prompted it, then prove
    # the allowlist does not turn off scanning for the rest of `_bmad/`.
    rendered_gitleaks_config="$PWD/.gitleaks.toml"
    gitleaks_fixture="$job_tmp/gitleaks-fixture"
    mkdir -p "$gitleaks_fixture/_bmad/_config"
    printf '%s\n' 'BMad content-hash regression fixture' >"$gitleaks_fixture/hash-source"
    manifest_hash="$(git hash-object "$gitleaks_fixture/hash-source")"
    printf '%s\n' \
        'type,name,module,path,hash' \
        "\"md\",\"key-screens\",\"bmm\",\"bmm/plan/bmad-ux/assets/key-screens.md\",\"$manifest_hash\"" \
        >"$gitleaks_fixture/_bmad/_config/files-manifest.csv"
    if ! run_quiet --in "$gitleaks_fixture" gitleaks-manifest-allowlisted \
        gitleaks detect --no-banner --redact --no-git --source . \
        --config "$rendered_gitleaks_config"; then
        err "gitleaks rejected the allowlisted BMad content-hash manifest"
    fi

    mkdir -p "$gitleaks_fixture/_bmad/other"
    cp "$gitleaks_fixture/_bmad/_config/files-manifest.csv" \
        "$gitleaks_fixture/_bmad/other/files-manifest.csv"
    if run_quiet --in "$gitleaks_fixture" gitleaks-manifest-narrow \
        gitleaks detect --no-banner --redact --no-git --source . \
        --config "$rendered_gitleaks_config"; then
        err "gitleaks allowlist is broader than _bmad/_config/files-manifest.csv"
    fi
else
    required gitleaks "secrets scan" || fail=1
fi

# Exercise the rendered exclusions without contacting any of the example hosts.
# The template-test runner has yq, but only the devcontainer guarantees lychee.
if [ "$profile" = web ]; then
    if have yq && have task; then
        python3 - <<'PYLINKS' || err "Astro external link validation contract failed"
import json
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

def read(path, query):
    return json.loads(subprocess.check_output(["yq", "-o=json", query, path]))

task = "validate:links:external"
tasks = read("Taskfile.yml", ".tasks")
assert tasks["ci"]["cmds"][-1]["task"] == task
assert all(task not in str(tasks[key]["cmds"]) for key in ("verify", "validate"))
assert "--offline" in tasks["validate:links"]["cmds"][0]
steps = read(".github/workflows/build.yml", ".jobs.build-test.steps")
assert [step["run"] for step in steps[-3:]] == ["task validate", "task test", "task " + task]

own = {"https://docs.example.org/new", "https://docs.example.org:8443/new"}
external = {
    "https://docs.example.org.net/new",
    "https://docs.example.org:443@attacker.org/new",
    "https://docsxexample.org/new",
}
patterns = read("lychee.toml", ".exclude")
urls = own | external
assert {url for url in urls if any(re.search(p, url) for p in patterns)} == own
if shutil.which("lychee"):
    with tempfile.TemporaryDirectory() as directory:
        probe = Path(directory, "probe.html")
        probe.write_text("".join(f'<a href="{url}">test</a>' for url in urls))
        links = subprocess.check_output(
            ["lychee", "--config", "lychee.toml", "--dump", probe], text=True
        )
        probe.unlink()
        assert set(links.splitlines()) == external, links

        # Only loopback URLs enter the live check. Prove the glob reaches
        # both levels even when an empty scan would also exit successfully.
        import os
        import threading
        from http.server import BaseHTTPRequestHandler, HTTPServer

        seen = set()

        class Handler(BaseHTTPRequestHandler):
            def do_GET(self):
                seen.add(self.path)
                self.send_response(404 if self.path == "/dead" else 200)
                self.end_headers()

        root = Path(directory)
        for name in ("Taskfile.yml", "lychee.toml"):
            shutil.copy(name, root)
        nested = root / "dist/nested"
        nested.mkdir(parents=True)
        with HTTPServer(("127.0.0.1", 0), Handler) as server:
            threading.Thread(target=server.serve_forever, daemon=True).start()
            base = f"http://127.0.0.1:{server.server_port}"
            (root / "dist/index.html").write_text(f'<a href="{base}/root">root</a>')
            try:
                for path in ("/ok", "/dead"):
                    (nested / "page.html").write_text(f'<a href="{base}{path}">link</a>')
                    result = subprocess.run(
                        ["task", task], cwd=root, timeout=30, text=True,
                        env=dict(os.environ, NO_PROXY="127.0.0.1", no_proxy="127.0.0.1"),
                        stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                    )
                    if path == "/ok":
                        assert result.returncode == 0 and seen == {"/root", "/ok"}, result.stdout
                    else:
                        assert result.returncode != 0 and "/dead" in seen, result.stdout
                        assert base + path in result.stdout and "404" in result.stdout, result.stdout
            finally:
                server.shutdown()
PYLINKS
    else
        have yq || required yq "Astro external link validation contract" || fail=1
        have task || required task "Astro external link validation contract" || fail=1
    fi
elif [ "$profile" != full ] && [ -f lychee.toml ]; then
    err "lychee.toml should only render for Astro"
fi

# ── 11. web-astro: the shipped toolchain works on a real Astro app ───
# The render ships eslint.config.js + prettier.config.cjs (with prettier-plugin-astro)
# but no app, so nothing above exercises them. Overlay a minimal Astro fixture
# (package.json + a few src files), install, and run the SHIPPED toolchain against
# it -- a broken config, plugin-API bump, or build regression fails HERE instead of
# in every generated site. Tools run via their binaries (not `task check`) so the
# intentionally-unbuilt esbuild/sharp scripts don't gate them and local plugins
# (eslint-plugin-astro, prettier-plugin-astro) resolve.
if [ "$profile" = "web" ] && [ -f eslint.config.js ]; then
    if ! have pnpm; then
        required pnpm "web-astro toolchain validation" || fail=1
    else
        grep -qF '# --- harmon-init security floors (template-owned; updated by copier update) ---' pnpm-workspace.yaml ||
            err "web-astro fixture: rendered pnpm-workspace.yaml is missing the template-owned security floors"
        grep -qF '# --- end harmon-init security floors; repository-local floors go below this line ---' pnpm-workspace.yaml ||
            err "web-astro fixture: rendered pnpm-workspace.yaml is missing the security-floor end marker (the copier-update boundary consumers add local floors below)"
        cp -R "$repo_root/tests/fixtures/web-astro/." .
        # cloudflare/wrangler-action needs a pre-installed wrangler now that
        # wranglerVersion is no longer pinned in the workflow (harmon-init#1347).
        if grep -Eq '^deploy_cloudflare_workers:[[:space:]]+(true|yes)$' .copier-answers.yml; then
            grep -q '"wrangler"' package.json ||
                err "web-astro fixture: package.json has no wrangler dependency — cloudflare/wrangler-action needs a pre-installed copy since wranglerVersion is no longer pinned"
        fi
        # wrangler pulls sharp in deeply enough that pnpm treats a failed sharp
        # install as fatal (unlike astro's own tolerated-optional pull of it).
        # sharp's installer prefers a contributor's global libvips (e.g. Homebrew's)
        # over its own bundled prebuilt when one is on PKG_CONFIG_PATH, and that
        # from-source build then fails without node-addon-api — a machine-local
        # false failure, never a CI one (runners carry no global libvips).
        SHARP_IGNORE_GLOBAL_LIBVIPS=1 pnpm install --silent >/dev/null 2>&1 || true
        if ! awk '
            /^snapshots:$/ { in_snapshots = 1; next }
            in_snapshots && /^  \047@astrojs\/astro2tsx@0\.1\.3(\047:|\()/ { in_target = 1; found_package = 1; next }
            in_target && /^  [^ ]/ { in_target = 0 }
            in_target && /^      '\''@emnapi\/runtime'\'': 1\.11\.3$/ { found_runtime = 1 }
            END { exit !( !found_package || found_runtime ) }
        ' pnpm-lock.yaml; then
            err "web-astro fixture: lockfile does not bind @astrojs/astro2tsx@0.1.3 to @emnapi/runtime@1.11.3"
        fi
        bin="node_modules/.bin"
        if [ ! -x "$bin/eslint" ] || [ ! -x "$bin/prettier" ] || [ ! -x "$bin/astro" ] || [ ! -x "$bin/wrangler" ]; then
            err "web-astro fixture: install did not provide the toolchain (see tests/fixtures/web-astro/package.json)"
        elif ! "$bin/eslint" . >/dev/null 2>&1; then
            "$bin/eslint" . || true
            err "web-astro fixture: ESLint failed"
        elif ! "$bin/prettier" --check . >/dev/null 2>&1; then
            "$bin/prettier" --check . || true
            err "web-astro fixture: prettier --check failed (prettier-plugin-astro)"
        elif ! "$bin/astro" check >/dev/null 2>&1; then
            "$bin/astro" check || true
            err "web-astro fixture: astro check (typecheck) failed"
        elif ! "$bin/astro" build >/dev/null 2>&1; then
            "$bin/astro" build || true
            err "web-astro fixture: astro build failed"
        elif ! "$bin/wrangler" --version >/dev/null 2>&1; then
            "$bin/wrangler" --version || true
            err "web-astro fixture: wrangler --version failed — a binary can be linked but unusable (e.g. workerd's own install failed) while pnpm install still exits 0, which is exactly what cloudflare/wrangler-action's pre-installed-copy fallback needs to not be true"
        else
            # Audit the rendered workspace's floors, never a fixture-owned copy.
            # pnpm exits nonzero for both advisories and registry failures; only
            # a high/critical findings table proves an advisory failure.
            audit_log="$job_tmp/web-astro-audit.log"
            if pnpm audit --audit-level=high >"$audit_log" 2>&1; then
                echo "web-astro fixture: pnpm audit clean at high severity"
                echo "web-astro: shipped toolchain (ESLint + Prettier/astro + astro check + build + wrangler) clean on a real app"
            else
                cat "$audit_log"
                if grep -Eq 'ERR_PNPM_(AUDIT|FETCH)|ENOTFOUND|EAI_AGAIN|ECONN|ETIMEDOUT' "$audit_log"; then
                    err "web-astro fixture: pnpm audit indeterminate (registry unreachable)"
                elif grep -Eiq '[│┃|][[:space:]]*(high|critical)[[:space:]]*[│┃|]' "$audit_log"; then
                    err "web-astro fixture: pnpm audit found high-severity advisories — raise the template-owned floor in pnpm-workspace.yaml.jinja"
                else
                    err "web-astro fixture: pnpm audit indeterminate (exited nonzero without a high/critical findings table or a registry error; read the log above)"
                fi
            fi
        fi
    fi
fi

# CHECKLIST.md must tell a Cloudflare-enabled consumer to add wrangler now that
# the deploy workflows no longer pin wranglerVersion (harmon-init#1347) — the
# template ships no package.json, so nothing else tells a fresh scaffold to.
if grep -Eq '^deploy_cloudflare_workers:[[:space:]]+(true|yes)$' .copier-answers.yml; then
    grep -q 'pnpm add -D wrangler' docs/CHECKLIST.md ||
        err "CHECKLIST.md does not instruct a Cloudflare-enabled consumer to add wrangler as a devDependency"
fi

# ── 12. web-app: the shipped ESLint config + tsc type-check a real React app ──
# Same idea as the web-astro check above, for the web-app (React) project type.
# The shipped config is ESLint 10 + type-aware linting (projectService), so the
# fixture mirrors a real app: src/routeTree.gen.ts (a codegen stand-in) registers
# the '/' route so createFileRoute type-checks, and convex/ carries its own
# tsconfig + _generated stubs — under projectService every linted TS file must
# belong to a project. The tsc steps guard that the shipped tests/a11y.spec.ts
# and the convex/ functions type-check with their devDeps installed.
if [ "$profile" = "webapp" ] && [ -f eslint.config.js ]; then
    if have pnpm; then
        cp -R "$repo_root/tests/fixtures/web-app/." .
        pnpm install --silent >/dev/null 2>&1 || true
        bin="node_modules/.bin"
        if run_quiet test-webapp-playwright test_installed_playwright "$PWD/node_modules"; then
            echo 'web-app: installed Playwright worker ceiling and lifecycle checks passed'
        else
            err "web-app fixture: Playwright worker ceiling tests failed"
        fi
        if [ ! -x "$bin/eslint" ] || [ ! -x "$bin/tsc" ]; then
            err "web-app fixture: install did not provide the toolchain (see tests/fixtures/web-app/package.json)"
        elif ! "$bin/eslint" . >/dev/null 2>&1; then
            "$bin/eslint" . || true
            err "web-app fixture: shipped eslint.config.js failed to lint a real React app"
        elif ! "$bin/tsc" --noEmit >/dev/null 2>&1; then
            "$bin/tsc" --noEmit || true
            err "web-app fixture: tsc --noEmit failed — the shipped tests/a11y.spec.ts must type-check with @playwright/test + @axe-core/playwright installed"
        elif ! "$bin/tsc" -p convex --noEmit >/dev/null 2>&1; then
            "$bin/tsc" -p convex --noEmit || true
            err "web-app fixture: tsc -p convex --noEmit failed — the convex/ functions must type-check under their own tsconfig"
        else
            echo "web-app: shipped ESLint + tsc type-check (root + convex) clean on a real React app"
        fi
    else
        required pnpm "web-app toolchain validation" || fail=1
    fi
fi

if [ "$fail" -ne 0 ]; then
    echo "test-template (${profile}): FAILED" >&2
    exit 1
fi
echo "test-template (${profile}): PASS"
