#!/usr/bin/env bash
# Test check-devflow-policy.sh against fixture repositories.
#
# ROOT-ONLY: the template ships the check without this suite, so a generated
# repository's verify never depends on one reader version's wording or defaults.
# Policies are the shipped .devflow.toml with fixed defaults and one edit, read
# by the real vendored reader. The live default rigor, default strategy and gate
# names may change freely; a change to the breadth tables, or to what a strategy
# needs, can require an update here. Stand-in readers cover only the paths
# around the reader.
set -euo pipefail
cd "$(dirname "$0")/.."

root="$PWD"
package="$root/.claude/skills/dev-flow-support"

tmp="$(mktemp -d "${TMPDIR:-/tmp}/check-devflow-policy.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

[ -f "$package/assets/devflow-policy.mjs" ] || fail "no vendored policy reader — run 'task sync:skills'"

# The base policy: the cases below need a default rigor that is not forensic and
# whose breadth holds every shipped strategy. The shipped `standard` breadth
# does; this suite does not set it.
base="$tmp/base.toml"
sed -e 's/^default_rigor .*/default_rigor = "standard"/' \
    -e 's/^default_strategy .*/default_strategy = "plan"/' "$root/.devflow.toml" >"$base"
gates="$(awk -F'"' '
    /^\[/ { on = ($0 == "[gates]") }
    on && /^(round_code|round_docs|secret_scan|pre_pr)[ =]/ { print $2 }' "$base" | sort -u)"
[ -n "$gates" ] || fail "the shipped policy names no gate targets"

# new_repo NAME — a repository with the check, the base policy, the shipped
# registry and the gate targets the policy names, but no vendored reader. Sets
# $repo.
new_repo() {
    repo="$tmp/$1"
    mkdir -p "$repo/scripts"
    cp "$root/scripts/check-devflow-policy.sh" "$repo/scripts/"
    cp "$base" "$repo/.devflow.toml"
    cp "$root/agent-registry.json" "$repo/"
    {
        printf 'version: "3"\ntasks:\n'
        printf '%s\n' "$gates" | sed 's/.*/  "&": { desc: gate, cmds: ["true"] }/'
    } >"$repo/Taskfile.yml"
}

# install_reader — vendor the real package. stand_in_reader JS — a fake reader.
install_reader() {
    mkdir -p "$repo/.claude/skills"
    cp -R "$package" "$repo/.claude/skills/"
}
stand_in_reader() {
    mkdir -p "$repo/.claude/skills/dev-flow-support/assets"
    printf '%s\n' "$1" >"$repo/.claude/skills/dev-flow-support/assets/devflow-policy.mjs"
}

# edit_policy SED — the base policy with one edit; an edit that matches
# nothing fails instead of testing the unedited file.
edit_policy() {
    sed "$1" "$base" >"$repo/.devflow.toml"
    ! cmp -s "$base" "$repo/.devflow.toml" || fail "policy edit changed nothing: $1"
}

# expect NAME STATUS TEXT... — run the check in $repo with $check_path as its
# PATH; it must exit STATUS and print every TEXT.
check_path="$PATH"
expect() {
    local name="$1" want="$2" status=0 output text
    shift 2
    output="$(PATH="$check_path" "$repo/scripts/check-devflow-policy.sh" 2>&1)" || status=$?
    [ "$status" -eq "$want" ] || fail "$name: expected exit $want, got $status: $output"
    for text in "$@"; do
        case "$output" in
        *"$text"*) ;;
        *) fail "$name: expected output containing '$text', got: $output" ;;
        esac
    done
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

new_repo stand-in
stand_in_reader 'throw new Error("reader crashed")'
expect "crashing reader" 1 "reader crashed" "does not accept"

stand_in_reader ''
expect "reader that prints nothing" 1 "named no rigor levels"

stand_in_reader 'console.log(JSON.stringify({ rigor: { order: [] }, breadth: { policy: "one" } }))'
expect "empty rigor order" 1 "named no rigor levels"

stand_in_reader 'console.log("ok")'
expect "output that is not JSON" 1 "cannot read the rigor order"

# The cause must come from the call that failed, on stderr and in the JSON.
stand_in_reader 'console.error("cause on stderr");
console.log(JSON.stringify({ cross_validation: { errors: [], indeterminate: ["no target list"] } }));
process.exitCode = 3;'
expect "indeterminate reader" 1 "cause on stderr" "no target list" "could not resolve .devflow.toml at the defaults (indeterminate, exit 3)"

# A PATH with every tool the check needs before it reaches node, but no node.
mkdir "$tmp/no-node-bin"
for tool in bash dirname; do
    ln -s "$(command -v "$tool")" "$tmp/no-node-bin/$tool"
done
check_path="$tmp/no-node-bin"
expect "missing node" 1 "node is required"
check_path="$PATH"

# ── The real reader ─────────────────────────────────────────────────
new_repo real
install_reader
expect "base policy" 0 "accepts .devflow.toml at all 6 rigor levels"

# Every shipped strategy is a valid default, although the smallest breadth
# cannot hold all of them.
strategies="$(sed -n 's/^\[strategy\.\(.*\)\]$/\1/p' "$base")"
[ -n "$strategies" ] || fail "the shipped policy names no strategies"
for strategy in $strategies; do
    sed "s/^default_strategy = .*/default_strategy = \"$strategy\"/" "$base" >"$repo/.devflow.toml"
    grep -q "^default_strategy = \"$strategy\"\$" "$repo/.devflow.toml" || fail "could not set default_strategy to $strategy"
    expect "default strategy $strategy" 0 "accepts .devflow.toml at all 6 rigor levels"
done

# Faults in the forensic profile, which is not the default: only a check that
# resolves every level finds them, and it must name that level.
forensic_rounds='/^\[rounds\.forensic\]$/,/^wall_clock_min/'
forensic_rigor='/^\[rigor\.forensic\]$/,/^description/'
for cap in '' 'challenge = "3"' 'challenge = true' 'challenge = -1'; do
    edit_policy "${forensic_rounds}s/^challenge .*/$cap/"
    expect "forensic cap '${cap:-missing}'" 1 '[rounds.forensic]' '"challenge"' "does not accept .devflow.toml at rigor forensic"
done
edit_policy "${forensic_rigor}s/^rounds .*/rounds = \"nowhere\"/"
expect "dangling rounds pointer" 1 "nowhere" "at rigor forensic"
edit_policy "${forensic_rigor}s/^breadth .*/breadth = \"nowhere\"/"
expect "dangling breadth pointer" 1 "nowhere" "at rigor forensic"

edit_policy 's/^default_rigor .*/default_rigor = "extreme"/'
expect "unknown default rigor" 1 "extreme" "at the defaults"
edit_policy 's/^round_code .*/round_code = "no-such-task"/'
expect "gate naming no target" 1 "no-such-task" "at the defaults"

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
