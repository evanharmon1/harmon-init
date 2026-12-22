#!/usr/bin/env bash
# check-devflow-policy.sh — fail when .devflow.toml does not mean what it says.
#
# A mistyped cap or a dangling pointer is valid TOML, so no linter sees it; it
# would surface only when an agent resolves its limits. The validator is the
# policy reader the skills sync vendors (dev-flow-support/assets/
# devflow-policy.mjs), the same one the Dev Loop skills resolve through. This
# script only calls it, so there is no second set of rules to keep in step.
#
# One `resolve` call checks only the rigor profile it resolves, so the reader
# runs once with the defaults and then once per level of its rigor order.
#
# Skips (exit 0, one line saying why): no .devflow.toml, where the built-in
# fallback applies; or no vendored reader, as in a fresh scaffold before the
# first `task sync:skills`. Everything else that keeps the reader from
# accepting the policy fails, its "indeterminate" exit 3 included.
set -euo pipefail
cd "$(dirname "$0")/.."

policy=.devflow.toml
registry=agent-registry.json
manifest=.skills-sync.yaml

fail() {
    echo "devflow-policy: $*" >&2
    exit 1
}

# -L: a dangling symlink is a broken policy, not an absent one.
if [ ! -e "$policy" ] && [ ! -L "$policy" ]; then
    echo "devflow-policy: no $policy — skipping (the reader's built-in fallback applies)"
    exit 0
fi

skills_dest=.claude/skills
if [ -f "$manifest" ]; then
    command -v yq >/dev/null 2>&1 || fail "yq is required to read $manifest"
    skills_dest="$(yq -r '.dest // ".claude/skills"' "$manifest")" || fail "cannot read dest from $manifest"
fi
reader="$skills_dest/dev-flow-support/assets/devflow-policy.mjs"

if [ ! -f "$reader" ]; then
    # The provenance stamp lists what the sync installed. A listed package with
    # no reader is a damaged install, not one that was never made.
    provenance="$skills_dest/.SKILLS_PROVENANCE"
    if [ -f "$provenance" ] && grep -Eq '^# managed:.*[ ,]dev-flow-support(,|[[:space:]]|$)' "$provenance"; then
        fail "$reader is missing although the skills sync installed dev-flow-support — run 'task sync:skills'"
    fi
    echo "devflow-policy: no policy reader at $reader — skipping (run 'task sync:skills' with the 'universal' category)"
    exit 0
fi

command -v node >/dev/null 2>&1 || fail "node is required to run $reader"
command -v jq >/dev/null 2>&1 || fail "jq is required to read the policy reader's output"

resolve() {
    node "$reader" resolve --policy "$policy" --registry "$registry" --taskfile-dir . "$@"
}

# The default resolution is what a run with no selection gets. On failure, run
# it again as text: the reader's messages are easier to read there than in JSON.
if ! resolved="$(resolve --json 2>/dev/null)"; then
    resolve >&2 || true
    fail "$reader refused $policy"
fi
levels="$(printf '%s\n' "$resolved" | jq -r '.rigor.order[]')" || fail "cannot read the rigor order from the output of $reader"
[ -n "$levels" ] || fail "$reader named no rigor levels, so no profile was checked"

checked=0
refused=
while IFS= read -r level; do
    status=0
    output="$(resolve --rigor "$level" 2>&1)" || status=$?
    if [ "$status" -ne 0 ]; then
        printf 'devflow-policy: rigor %s (reader exit %s):\n%s\n' "$level" "$status" "$output" >&2
        refused="$refused $level"
    fi
    checked=$((checked + 1))
done <<EOF
$levels
EOF
[ -z "$refused" ] || fail "$reader refused $policy at rigor:$refused"

echo "devflow-policy OK: $reader accepts $policy at all $checked rigor levels"
