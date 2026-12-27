#!/usr/bin/env bash
# test-copier-validators.sh — guard the answer validators that keep unsafe
# characters out of paths rendered into Taskfile commands.
#
# These validators are the ONLY thing standing between a user-supplied
# destination and an invalid generated Taskfile: `bunches_directory` and
# `obsidian_directory` are interpolated into a YAML plain scalar that is then
# parsed as a single-quoted shell word, so a `:` breaks the YAML and a `'`
# breaks the shell. Nothing else covers them — the render profiles only exercise
# the defaults, and test-meta-install.sh calls the script directly, bypassing
# copier entirely. Without this, deleting a character from a validator leaves
# every other test green while generated repos break.
#
# Rejections are cheap: copier validates answers before rendering any file, so
# only the final accepted case pays for a full render.
set -euo pipefail

repo="$(git rev-parse --show-toplevel)"
cd "$repo"

# copier itself is not optional here: this script IS one of the primary
# template-render gates, so a local skip would report `task verify` green
# while validating nothing. copier is now preinstalled in the devcontainer
# image and installed by `task install` on every other host
# (scripts/install-copier.sh), so there is no supported environment where it
# is legitimately absent — fail loudly instead of silently skipping. See #921.
if ! command -v copier >/dev/null 2>&1; then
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

work="$(mktemp -d -t harmon-init-validators-XXXXXX)"
trap 'rm -rf "$work"' EXIT

failures=0
pass() {
    echo "  ok — $1"
    return 0
}
fail() {
    echo "  FAIL — $1" >&2
    failures=$((failures + 1))
    return 0
}

# Read literal YAML only: consumers inspect a release tag before trusting a run.
check_sensitive_questions() {
    yq -o=json '.' "$1" >"$work/questions.json" || return 1
    python3 - "$work/questions.json" <<'PYTHON'
import json
import re
import sys

with open(sys.argv[1], encoding="utf-8") as source:
    config = json.load(source)
marker = "[security-sensitive]"
# Independent documented baseline: removing BOTH markers must still fail.
# Includes every legacy confirm-answers.sh key present in copier.yml;
# setup_github/setup_labels/setup_branch_protection are not questions here.
required = set("""
author_git_provider_username github_org github_owner_kind code_owner
claude_authorized_members use_renovate_preset
snyk_scan_schedule notification_channel use_pushover ci_runner ci_runner_labels
use_release_please use_skills_sync use_shared_agents
use_foreman ci_app_integration_id foreman_additional_trusted_actors
trusted_orchestrator_actor_ids use_codeql use_codex_review use_codex_cloud_review
use_claude_review claude_review_actor_id claude_review_actor_login
use_coderabbit coderabbit_review_trigger use_gemini_code_assist use_greptile devcontainer tailscale_required
use_antigravity_cli use_copilot_cli use_alternative_claude_providers use_fly_sprites
git_init github_remote_create github_release_init bunch_add bunches_directory
obsidian_project_add obsidian_directory run_task_install
""".split())
questions = {key: value for key, value in config.items()
             if not key.startswith("_") and isinstance(value, dict) and "type" in value}
listed = config.get("_sensitive_questions")
errors = []
if not isinstance(listed, list) or not listed or not all(isinstance(key, str) for key in listed):
    sys.exit("_sensitive_questions must be a nonempty list of question keys")
if len(listed) != len(set(listed)):
    errors.append("_sensitive_questions contains duplicate keys")
listed = set(listed)
marked = {key for key, value in questions.items()
          if isinstance(value.get("help"), str) and value["help"].startswith(marker)}
legacy_sensitive = {key for key, value in questions.items()
                    if isinstance(value.get("help"), str)
                    and re.search(r"security-sensitive|dangerously", value["help"], re.IGNORECASE)}
for key in sorted(legacy_sensitive - (marked & listed)):
    errors.append(f"legacy-sensitive help requires prefix and catalog entry: {key}")
for key in sorted(listed & questions.keys()):
    question = questions[key]
    if question.get("when") is False:
        errors.append(f"hidden variable cannot be sensitive: {key}")
    elif "when" in question and question["when"] is not True:
        default = question.get("default")
        if isinstance(default, str) and "[[" in default and "]]" in default:
            errors.append(f"gated Jinja default cannot be sensitive: {key}")
for key in sorted(required - listed):
    errors.append(f"documented sensitive question missing from catalog: {key}")
for key in sorted(listed - questions.keys()):
    errors.append(f"sensitive key is not a question: {key}")
for key in sorted(listed - marked):
    errors.append(f"sensitive question missing help marker: {key}")
for key in sorted(marked - listed):
    errors.append(f"help marker missing catalog entry: {key}")
if errors:
    sys.exit("\n".join(errors))
PYTHON
}

echo "==> security-sensitive questions have a non-rendering catalog and help markers"
if check_sensitive_questions "$repo/copier.yml"; then
    pass "all documented sensitive questions have matching catalog and help markers"
else
    fail "security-sensitive question metadata is inconsistent"
fi

# Mutate fixtures and exercise the same checker used on the real configuration.
for mutation in missing-marker missing-entry unknown-question missing-both missing-renovate-markers duplicate-entry \
    legacy-sensitive-help legacy-dangerous-help hidden-variable gated-jinja-default; do
    cp "$repo/copier.yml" "$work/sensitive.yml"
    case "$mutation" in
    missing-marker) yq -i '.code_owner.help = "CODE OWNER: missing marker"' "$work/sensitive.yml" ;;
    missing-entry) yq -i 'del(._sensitive_questions[] | select(. == "code_owner"))' "$work/sensitive.yml" ;;
    unknown-question) yq -i '._sensitive_questions += ["no_such_question"]' "$work/sensitive.yml" ;;
    missing-both)
        yq -i 'del(._sensitive_questions[] | select(. == "code_owner")) | .code_owner.help = "CODE OWNER: missing marker"' "$work/sensitive.yml"
        ;;
    missing-renovate-markers)
        yq -i 'del(._sensitive_questions[] | select(. == "use_renovate_preset")) | .use_renovate_preset.help = "RENOVATE: missing marker"' "$work/sensitive.yml"
        ;;
    legacy-sensitive-help)
        yq -i '.project_description.help = "A SeCuRiTy-SeNsItIvE option"' "$work/sensitive.yml"
        ;;
    legacy-dangerous-help)
        yq -i '.project_description.help = "Run DANGEROUSLY without confirmation"' "$work/sensitive.yml"
        ;;
    hidden-variable)
        yq -i '.devcontainer_image.help = "[security-sensitive] Image" | ._sensitive_questions += ["devcontainer_image"]' "$work/sensitive.yml"
        ;;
    gated-jinja-default)
        yq -i '.deploy_cloudflare_workers.help = "[security-sensitive] Deploy" | ._sensitive_questions += ["deploy_cloudflare_workers"]' "$work/sensitive.yml"
        ;;
    duplicate-entry) yq -i '._sensitive_questions += ["code_owner"]' "$work/sensitive.yml" ;;
    esac
    if check_sensitive_questions "$work/sensitive.yml" >"$work/sensitive.log" 2>&1; then
        fail "accepted security-sensitive metadata fixture: $mutation"
    else
        pass "rejected security-sensitive metadata fixture: $mutation"
    fi
done

# Name the real cause when a render dies on copier's dirty-tree wip commit
# having swept in a registered git worktree (e.g. an agent worktree under
# .claude/worktrees/). Such a directory is a gitlink with no `.gitmodules`
# entry, so the nested clone reports a submodule error in a repo with no
# submodules — and the operator's diff is usually nowhere near it.
hint_stale_worktree() {
    if grep -q 'No url found for submodule path' "$work/render.log"; then
        echo "      hint: a registered git worktree inside this checkout was staged as a gitlink by copier's dirty-tree commit (this repo has no submodules). Gitignore it, or remove it with 'git worktree remove' / 'git worktree prune'." >&2
    fi
}

# One render attempt. Echoes nothing; returns copier's exit status.
render() {
    local answer="$1" out="$2"
    rm -rf "$out"
    copier copy --vcs-ref=HEAD --trust --defaults --skip-tasks \
        --data project_name="Validator Test" \
        --data project_slug="validator-test" \
        --data bunch_add=true \
        --data "bunches_directory=$answer" \
        . "$out" >"$work/render.log" 2>&1
}

render_coder_uri() {
    local answer="$1" out="$2"
    rm -rf "$out"
    copier copy --vcs-ref=HEAD --trust --defaults --skip-tasks \
        --data project_name="Validator Test" \
        --data project_slug="validator-test" \
        --data "devcontainer_coder_folder_uri=$answer" \
        . "$out" >"$work/render.log" 2>&1
}

render_runner_labels() {
    local answer="$1" out="$2"
    rm -rf "$out"
    copier copy --vcs-ref=HEAD --trust --defaults --skip-tasks \
        --data project_name="Validator Test" \
        --data project_slug="validator-test" \
        --data ci_runner=self-hosted \
        --data "ci_runner_labels=$answer" \
        . "$out" >"$work/render.log" 2>&1
}

render_hosted_runner() {
    local out="$1"
    rm -rf "$out"
    copier copy --vcs-ref=HEAD --trust --defaults --skip-tasks \
        --data project_name="Validator Test" \
        --data project_slug="validator-test" \
        --data ci_runner=ubuntu-latest \
        . "$out" >"$work/render.log" 2>&1
}

echo "==> self-hosted runner labels enforce safe, complete label lists"
if render_runner_labels 'self-hosted,linux,x64,contraption' "$work/good-runner-labels"; then
    if grep -Fq 'CI_RUNS_ON' "$work/good-runner-labels/.github/workflows/build.yml" &&
        grep -Fq '"contraption"' "$work/good-runner-labels/.github/workflows/build.yml"; then
        pass "accepted and rendered a valid custom runner label list"
    else
        fail "valid custom runner labels did not reach the workflow fallback"
    fi
else
    fail "rejected a valid custom runner label list"
    sed 's/^/      /' "$work/render.log" >&2
    hint_stale_worktree
fi

for bad_runner_labels in \
    'linux,x64' \
    'self-hosted,,linux' \
    'self-hosted,bad label' \
    'self-hosted,$unsafe'; do
    if render_runner_labels "$bad_runner_labels" "$work/bad-runner-labels"; then
        fail "accepted unsafe or incomplete runner labels: $bad_runner_labels"
    elif grep -q 'Validation error' "$work/render.log"; then
        pass "rejected unsafe or incomplete runner labels"
    else
        fail "rejected runner labels for an unexpected reason: $bad_runner_labels"
        sed 's/^/      /' "$work/render.log" >&2
        hint_stale_worktree
    fi
done

echo "==> GitHub-hosted runner JSON renders without surrounding whitespace"
if render_hosted_runner "$work/hosted-runner"; then
    if grep -Fq -- "--ci-runs-on '\"ubuntu-latest\"'" "$work/hosted-runner/Taskfile.yml"; then
        pass "rendered the canonical GitHub-hosted runner JSON"
    else
        fail "GitHub-hosted runner JSON was not canonical in the generated setup task"
    fi
else
    fail "could not render the GitHub-hosted runner profile"
    sed 's/^/      /' "$work/render.log" >&2
    hint_stale_worktree
fi

render_owner_kind() {
    local org="$1" kind="$2" out="$3"
    rm -rf "$out"
    copier copy --vcs-ref=HEAD --trust --defaults --skip-tasks \
        --data project_name="Validator Test" \
        --data project_slug="validator-test" \
        --data author_git_provider_username=validator-author \
        --data "github_org=$org" \
        --data "github_owner_kind=$kind" \
        . "$out" >"$work/render.log" 2>&1
}

echo "==> github_owner_kind refuses organization for the author's own account"
if render_owner_kind validator-author organization "$work/bad-owner-kind"; then
    fail "accepted github_owner_kind=organization for the author's own account"
elif grep -q 'Validation error' "$work/render.log"; then
    pass "rejected github_owner_kind=organization for the author's own account"
else
    fail "rejected organization for the author's own account for an unexpected reason"
    sed 's/^/      /' "$work/render.log" >&2
    hint_stale_worktree
fi
for owner_case in 'validator-author user' 'test-org organization'; do
    owner_org="${owner_case% *}"
    owner_kind="${owner_case#* }"
    if render_owner_kind "$owner_org" "$owner_kind" "$work/good-owner-kind"; then
        pass "accepted github_org=$owner_org with github_owner_kind=$owner_kind"
    else
        fail "rejected github_org=$owner_org with github_owner_kind=$owner_kind"
        sed 's/^/      /' "$work/render.log" >&2
        hint_stale_worktree
    fi
done

echo "==> unsafe characters are rejected at answer time"
# Each of these breaks the YAML scalar, the shell quoting, or both.
i=0
for bad in "/tmp/Vault: Work" "~/Bob's Vault" '~/say "hi"' '~/a$b' '~/a#b' '~/a`b`c' '~/a\b'; do
    i=$((i + 1))
    if render "$bad" "$work/bad-$i"; then
        fail "accepted an unsafe destination: $bad"
    elif grep -q 'Validation error' "$work/render.log"; then
        pass "rejected: $bad"
    else
        fail "rejected $bad, but not by the validator — copier failed for another reason"
        sed 's/^/      /' "$work/render.log" >&2
        hint_stale_worktree
    fi
done

echo "==> an ordinary path containing a space still renders and parses"
if render '~/Fine Vault' "$work/good"; then
    if grep -q "meta-install.sh bunch 'Validator Test' '~/Fine Vault'" "$work/good/Taskfile.yml"; then
        pass "destination rendered into the install command"
    else
        fail "destination did not render as expected"
    fi
    if (cd "$work/good" && task --list >/dev/null 2>&1); then
        pass "generated Taskfile parses"
    else
        fail "generated Taskfile does not parse"
    fi
else
    fail "rejected a valid path containing a space"
    sed 's/^/      /' "$work/render.log" >&2
    hint_stale_worktree
fi

echo "==> the Coder README badge accepts only a captured Dev Containers URI"
if render_coder_uri 'vscode-remote://dev-container%2B7b7d@ssh-remote+coder.dev/workspaces/test' "$work/escaped-coder-uri"; then
    if grep -Fq 'vscode.dev/redirect?url=vscode%3A//vscode-remote/dev-container%252B7b7d' "$work/escaped-coder-uri/README.md"; then
        pass "accepted and safely wrapped the capture helper's percent-encoded separator"
    else
        fail "accepted the percent-encoded separator but rendered the wrong external protocol URL"
    fi
else
    fail "rejected the capture helper's percent-encoded separator"
    sed 's/^/      /' "$work/render.log" >&2
    hint_stale_worktree
fi

for bad_coder_uri in \
    'vscode://ms-vscode-remote.remote-containers/cloneInVolume' \
    'VSCODE-REMOTE://dev-container+7b7d@ssh-remote+coder.dev/workspaces/test' \
    'vscode-remote://dev-container+7b7d' \
    'vscode-remote://dev-container+zz@ssh-remote+coder.dev/workspaces/test' \
    'vscode-remote://dev-container+7b7@ssh-remote+coder.dev/workspaces/test' \
    'vscode-remote://dev-container+7b7d@ssh-remote+coder.dev/not-a-workspace'; do
    if render_coder_uri "$bad_coder_uri" "$work/bad-coder-uri"; then
        fail "accepted an incomplete captured Coder folder URI: $bad_coder_uri"
    elif grep -q 'Validation error' "$work/render.log"; then
        pass "rejected an incomplete captured Coder folder URI"
    else
        fail "rejected the incomplete captured URI for an unexpected reason"
        sed 's/^/      /' "$work/render.log" >&2
        hint_stale_worktree
    fi
done

# copier is installed from two places that cannot see each other: the shared
# devcontainer image (from images/devcontainer/versions.env, baked in — that
# file is also what images/devcontainer/bootstrap-remote.sh reads, so the pin
# now covers remote environments too) and scripts/install-copier.sh
# (`task install` on every other brew-less host).
# Renovate bumps each independently, so nothing else catches them drifting
# apart — a stale image pin would silently ship every devcontainer an older
# copier than every other host installs. Both files sit in Renovate's
# "Devcontainer" group (images/devcontainer/** and scripts/**), so a release
# bumps both in ONE PR and this check passes or fails as a unit.
#
# This runs in required CI too (build.yml's repo-guards job runs test:suite after
# the copier install) — a guard that only runs locally would miss the case it
# exists for: a Renovate bump that moves one pin and not the other arrives as a
# PR. Scope note: CI still installs copier UNPINNED, here and in the
# template-test matrix, so the version CI renders with is not the pinned one.
# Pinning every copier execution across the workflows is its own unit of work
# (#966), as is binding verify's target list to the workflow's (#962).
#
# This check lives here (root-only, no template/ twin) rather than in
# scripts/test-tasks.sh, which IS a byte-identical twin shipped to generated
# repos that have neither file. See #921.
echo "==> copier version pins agree between the devcontainer image and install-copier.sh"
pin_from() {
    # $1 = file, $2 = ERE capturing the whole `NAME=<version>` assignment.
    # `|| true` on the pipeline so a no-match returns EMPTY rather than killing
    # the script: under `set -euo pipefail` a failing grep inside a command
    # substitution aborts silently, with a non-zero exit and no diagnostic —
    # fail-closed, but unexplained. Emptiness is the signal the explicit
    # `[ -n ... ] || fail` checks below turn into a named failure. grep's own
    # stderr is deliberately NOT redirected, so a missing file still says so.
    grep -m1 -oE "$2" "$1" | cut -d= -f2 | tr -d '"' || true
}
image_pin="$(pin_from "$repo/images/devcontainer/versions.env" '^COPIER_VERSION=[^[:space:]]+')"
install_pin="$(pin_from "$repo/scripts/install-copier.sh" '^COPIER_VERSION=[^[:space:]]+')"

[ -n "$image_pin" ] || fail "images/devcontainer/versions.env: no 'COPIER_VERSION=' found"
[ -n "$install_pin" ] || fail "scripts/install-copier.sh: no 'COPIER_VERSION=' found"

if [ -n "$image_pin" ] && [ -n "$install_pin" ]; then
    if [ "$image_pin" != "$install_pin" ]; then
        fail "copier version pins disagree: image=${image_pin}, install-copier.sh=${install_pin}"
    else
        echo "  ok — both pin ${image_pin}"
    fi
fi

echo "==> decisions_seed_date accepts only a real calendar date"
render_seed_date() {
    local answer="$1" out="$2"
    rm -rf "$out"
    copier copy --vcs-ref=HEAD --trust --defaults --skip-tasks \
        --data project_name="Validator Test" \
        --data project_slug="validator-test" \
        --data "decisions_seed_date=$answer" \
        . "$out" >"$work/render.log" 2>&1
}
for bad_date in 2026-99-99 2026-00-10 2025-02-29 2026-04-31 2026-13-01 20260101 2026-1-1 yesterday '２０２６-０８-３０' '٢٠٢٦-٠٨-٣٠' $'2026-08-30\n'; do
    if render_seed_date "$bad_date" "$work/bad-date"; then
        fail "accepted an impossible seed date: $bad_date"
    elif grep -q 'Validation error' "$work/render.log"; then
        pass "rejected: $bad_date"
    else
        fail "rejected $bad_date, but not by the validator — copier failed for another reason"
        sed 's/^/      /' "$work/render.log" >&2
        hint_stale_worktree
    fi
done
for good_date in 2024-02-29 2026-12-31 2000-02-29; do
    if render_seed_date "$good_date" "$work/good-date"; then
        if [ -f "$work/good-date/docs/decisions/${good_date}-record-architecture-decisions.md" ] &&
            grep -q "^Date: ${good_date}\$" "$work/good-date/docs/decisions/${good_date}-record-architecture-decisions.md" &&
            grep -q "${good_date}-record-architecture-decisions.md" "$work/good-date/docs/decisions/index.md"; then
            pass "accepted $good_date and named, dated, and linked the seed record by it"
        else
            fail "accepted $good_date but the seed record was not rendered by that date"
        fi
    else
        fail "rejected a valid seed date: $good_date"
        sed 's/^/      /' "$work/render.log" >&2
        hint_stale_worktree
    fi
done

# Compare the same current template with the nine identity questions exposed
# and hidden. Only persistence may change; no historical migration fixture.
echo "==> identity defaults preserve generated content and persist all nine answers"
identity_source="$work/identity-source"
mkdir -p "$identity_source"
cp "$repo/copier.yml" "$identity_source/copier.yml"
cp -a "$repo/template" "$identity_source/template"
cp -a "$repo/partials" "$identity_source/partials"
render_identity_defaults() {
    copier copy --trust --defaults --skip-tasks \
        --data project_name="Identity Test" --data git_init=false \
        --data decisions_seed_date=2026-11-04 \
        "$identity_source" "$1" >"$work/identity.log" 2>&1
}
if render_identity_defaults "$work/identity-new"; then
    yq -o=json '.' "$work/identity-new/.copier-answers.yml" >"$work/identity-answers.json"
    if python3 - "$work/identity-answers.json" <<'PYTHON'
import json
import sys

expected = dict(
    author_first_name="Evan", author_last_name="Harmon",
    author_full_name="Evan Harmon", author_email="evan@evanharmon.com",
    author_url="https://evanharmon.com", author_git_provider_username="evanharmon1",
    organization="Harmon Lab", organization_url="https://harmonlab.net",
    organization_email="evan@evanharmon.com",
)
with open(sys.argv[1], encoding="utf-8") as source:
    answers = json.load(source)
assert {key: answers.get(key) for key in expected} == expected, answers
PYTHON
    then
        pass "all nine unchanged identity defaults persist"
    else
        fail "identity defaults missing or changed in saved answers"
    fi
    # Restore exactly the previous hidden behaviour in this temporary source.
    for key in author_first_name author_last_name author_full_name author_email \
        author_url author_git_provider_username organization organization_url organization_email; do
        yq -i ".$key.when = false" "$identity_source/copier.yml"
    done
    if render_identity_defaults "$work/identity-old"; then
        # The workspace's Peacock color is random on every copy; hold this
        # unrelated nondeterministic file fixed for the content comparison.
        cp "$work/identity-old/identity-test.code-workspace" "$work/identity-new/identity-test.code-workspace"
        yq -o=json '.' "$work/identity-old/.copier-answers.yml" >"$work/identity-old.json"
        if python3 - "$work/identity-old.json" "$work/identity-answers.json" <<'PYTHON'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as source:
    old = json.load(source)
with open(sys.argv[2], encoding="utf-8") as source:
    new = json.load(source)
keys = """author_first_name author_last_name author_full_name author_email
          author_url author_git_provider_username organization organization_url
          organization_email""".split()
assert all(key not in old for key in keys), old
for key in keys:
    del new[key]
assert old == new, (old, new)
PYTHON
        then
            pass "saved answers differ only by nine newly persisted values"
        else
            fail "default answers changed beyond identity persistence"
        fi
        if diff -r --exclude=.copier-answers.yml "$work/identity-old" "$work/identity-new" >"$work/identity.diff"; then
            pass "default generated content is byte-identical (workspace random color held fixed)"
        else
            fail "identity exposure changed default generated content"
            cat "$work/identity.diff" >&2
        fi
    else
        fail "hidden-identity baseline failed to render"
        cat "$work/identity.log" >&2
    fi
else
    fail "identity defaults failed to render"
    cat "$work/identity.log" >&2
fi

if [ "$failures" -gt 0 ]; then
    echo "test-copier-validators: FAILED ($failures)" >&2
    exit 1
fi
echo "test-copier-validators: PASS"
