#!/usr/bin/env bash
# Test check-devflow-policy.sh against fixture repositories.
#
# Every fixture is written here, so a repository that retunes its own
# .devflow.toml cannot break this test. The refusal cases run the real vendored
# reader; before the first `task sync:skills` there is none, and only the skip
# and failure paths around the reader are tested.
set -euo pipefail
cd "$(dirname "$0")/.."

check="$PWD/scripts/check-devflow-policy.sh"
skills_dest=.claude/skills
if [ -f .skills-sync.yaml ]; then
    skills_dest="$(yq -r '.dest // ".claude/skills"' .skills-sync.yaml)"
fi
real_package="$PWD/$skills_dest/dev-flow-support"

tmp="$(mktemp -d "${TMPDIR:-/tmp}/check-devflow-policy.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

# policy [KEY=VALUE...] — a complete policy on stdout, with one part replaced.
# The forensic profile is never the default one, so a fault there is found only
# by a check that resolves every level.
policy() {
    local default_rigor='"standard"' forensic_rounds='"forensic"' forensic_challenge='challenge = 0' round_code='"verify"'
    local arg level rounds challenge
    for arg in "$@"; do
        case "$arg" in
        default_rigor=*) default_rigor="${arg#*=}" ;;
        forensic_rounds=*) forensic_rounds="${arg#*=}" ;;
        forensic_challenge=*) forensic_challenge="${arg#*=}" ;;
        round_code=*) round_code="${arg#*=}" ;;
        *) fail "unknown policy fixture key: $arg" ;;
        esac
    done
    cat <<EOF
schema_version = 2
default_rigor = $default_rigor
default_strategy = "plan"
rigor_order = ["cursory", "light", "standard", "thorough", "deep", "forensic"]
tier_order = ["micro", "economy", "standard", "frontier", "apex"]

[breadth.one]
max_agent_runs = 1
max_parallel_agents = 1
max_in_flight = 1

[gates]
round_code = $round_code
round_docs = "check"
secret_scan = "security:secrets"
pre_pr = "security"
docs_only_paths = ["docs/**"]

[convergence]
converged = { all = [{ predicate = "no_gating_findings" }] }
diverging = { any = [{ predicate = "count_rising", increases = 2 }] }

[strategy.plan]
topology = "single-agent"
planning = "explicit"
delegation = "none"
human_gates = []
EOF
    for level in orchestrator implementer challenger reviewer integrator; do
        printf '\n[role.%s]\ntier = "standard"\nfamilies = ["claude"]\n' "$level"
    done
    for level in cursory light standard thorough deep forensic; do
        rounds="\"$level\""
        challenge='challenge = 0'
        if [ "$level" = forensic ]; then
            rounds="$forensic_rounds"
            challenge="$forensic_challenge"
        fi
        cat <<EOF

[rigor.$level]
rounds = $rounds
breadth = "one"

[rounds.$level]
$challenge
review = 0
integration = 0
remediation = 1
min_rounds = 0
wall_clock_min = 60
EOF
    done
}

# new_repo NAME — a repository with the check, a valid policy and the gate
# targets it names, but no vendored reader. Sets $repo.
new_repo() {
    repo="$tmp/$1"
    mkdir -p "$repo/scripts"
    cp "$check" "$repo/scripts/"
    policy >"$repo/.devflow.toml"
    cat >"$repo/agent-registry.json" <<'EOF'
{
  "families": [
    { "slug": "claude", "models": [{ "slug": "opus", "display_name": "Opus", "tier": "standard" }] }
  ],
  "harnesses": [
    {
      "slug": "claude-code",
      "family_constraint": { "kind": "fixed", "family": "claude" },
      "roles": ["implementer", "challenger", "reviewer", "integrator"],
      "can_restrict_writes": true
    }
  ],
  "finders": []
}
EOF
    cat >"$repo/Taskfile.yml" <<'EOF'
version: "3"
tasks:
  verify: { desc: gate, cmds: ["true"] }
  check: { desc: gate, cmds: ["true"] }
  security: { desc: gate, cmds: ["true"] }
  security:secrets: { desc: gate, cmds: ["true"] }
EOF
}

# install_reader [FILE] — vendor the real package, or FILE as a stand-in reader.
install_reader() {
    local package="$repo/.claude/skills/dev-flow-support"
    mkdir -p "$package"
    if [ "$#" -eq 0 ]; then
        cp -R "$real_package/." "$package/"
    else
        mkdir -p "$package/assets"
        cp "$1" "$package/assets/devflow-policy.mjs"
    fi
}

# expect NAME STATUS TEXT — run the check in $repo with $check_path as its
# PATH; it must exit STATUS and print TEXT.
check_path="$PATH"
expect() {
    local status=0 output
    output="$(PATH="$check_path" "$repo/scripts/check-devflow-policy.sh" 2>&1)" || status=$?
    [ "$status" -eq "$2" ] || fail "$1: expected exit $2, got $status: $output"
    case "$output" in
    *"$3"*) ;;
    *) fail "$1: expected output containing '$3', got: $output" ;;
    esac
}

# ── Skips: nothing to check, said in one line ───────────────────────
new_repo no-policy
rm "$repo/.devflow.toml"
expect "absent policy" 0 "no .devflow.toml — skipping"

new_repo no-reader
expect "reader never vendored" 0 "no policy reader at .claude/skills/dev-flow-support/assets/devflow-policy.mjs — skipping"

mkdir -p "$repo/.claude/skills"
printf '# managed: claim, wrap\n' >"$repo/.claude/skills/.SKILLS_PROVENANCE"
expect "sync without dev-flow-support" 0 "skipping"

# ── Failures around the reader: never a pass ────────────────────────
printf '# managed: claim, dev-flow-support, wrap\n' >"$repo/.claude/skills/.SKILLS_PROVENANCE"
expect "installed package without its reader" 1 "is missing although the skills sync installed dev-flow-support"

new_repo crash
printf 'throw new Error("reader crashed")\n' >"$tmp/crash.mjs"
install_reader "$tmp/crash.mjs"
expect "crashing reader" 1 "reader crashed"

new_repo silent
: >"$tmp/silent.mjs"
install_reader "$tmp/silent.mjs"
expect "reader that prints nothing" 1 "named no rigor levels"

new_repo empty-order
printf 'console.log(JSON.stringify({ rigor: { order: [] } }))\n' >"$tmp/empty-order.mjs"
install_reader "$tmp/empty-order.mjs"
expect "empty rigor order" 1 "named no rigor levels"

new_repo not-json
printf 'console.log("ok")\n' >"$tmp/not-json.mjs"
install_reader "$tmp/not-json.mjs"
expect "output that is not JSON" 1 "cannot read the rigor order"

new_repo indeterminate
printf 'console.log("indeterminate: no target list"); process.exitCode = 3\n' >"$tmp/indeterminate.mjs"
install_reader "$tmp/indeterminate.mjs"
expect "indeterminate reader" 1 "indeterminate: no target list"

# A PATH with every tool the check needs before it reaches node, but no node.
new_repo no-node
install_reader "$tmp/silent.mjs"
mkdir "$tmp/no-node-bin"
for tool in bash dirname; do
    ln -s "$(command -v "$tool")" "$tmp/no-node-bin/$tool"
done
check_path="$tmp/no-node-bin"
expect "missing node" 1 "node is required"
check_path="$PATH"

# ── The real reader ─────────────────────────────────────────────────
if [ ! -f "$real_package/assets/devflow-policy.mjs" ]; then
    echo "check-devflow-policy tests OK (skip and failure paths only: no vendored reader; run 'task sync:skills')"
    exit 0
fi

new_repo real
install_reader
expect "valid policy" 0 "accepts .devflow.toml at all 6 rigor levels"

# refuse NAME TEXT [KEY=VALUE...] — the real reader must refuse the policy with
# that part replaced, and its own message must reach the output.
refuse() {
    local name="$1" text="$2"
    shift 2
    policy "$@" >"$repo/.devflow.toml"
    expect "$name" 1 "$text"
}

for cap in '' 'challenge = "3"' 'challenge = true' 'challenge = -1'; do
    refuse "forensic cap '${cap:-missing}'" 'devflow-policy: [rounds.forensic]' "forensic_challenge=$cap"
    expect "forensic cap '${cap:-missing}' names the cap" 1 '"challenge"'
    expect "forensic cap '${cap:-missing}' fails that level alone" 1 "at rigor: forensic"
done
refuse "dangling rounds pointer" "nowhere" 'forensic_rounds="nowhere"'
refuse "unknown default rigor" "extreme" 'default_rigor="extreme"'
refuse "gate naming no target" "no-such-task" 'round_code="no-such-task"'

printf 'rigor_order = [\n' >"$repo/.devflow.toml"
expect "invalid TOML" 1 "could not read/parse --policy"

rm "$repo/.devflow.toml"
ln -s missing.toml "$repo/.devflow.toml"
expect "dangling policy symlink" 1 "could not read/parse --policy"

# A custom dest in the sync manifest moves the reader; the check must follow.
new_repo custom-dest
install_reader
mkdir "$repo/vendor"
mv "$repo/.claude/skills" "$repo/vendor/skills"
printf 'dest: vendor/skills\n' >"$repo/.skills-sync.yaml"
expect "custom skills dest" 0 "vendor/skills/dev-flow-support/assets/devflow-policy.mjs accepts"

echo "check-devflow-policy tests OK"
