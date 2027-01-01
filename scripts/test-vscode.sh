#!/usr/bin/env bash
# Render the template profiles and check the shipped .vscode/tasks.json and
# launch.json: valid JSON, only Taskfile targets the profile really has, only
# the debug targets its stack supports, and the root copy equal to the general
# render.
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/test-vscode.XXXXXX")"
trap 'rm -rf "$work"' EXIT

fail=0
err() {
    echo "FAIL: $*" >&2
    fail=1
}

# has <json-file> <jq-filter>
has() {
    jq -e "$2" "$1" >/dev/null
}

# expect <label> <yes|no> <json-file> <jq-filter>
expect() {
    local got=no
    if has "$3" "$4"; then got=yes; fi
    [ "$got" = "$2" ] || err "$1: expected $2 for $4"
}

for profile in minimal web webapp iac full meta; do
    dest="$work/$profile"
    "$repo_root/scripts/test-template.sh" "$profile" render-only "$dest" "$repo_root"

    tasks="$dest/.vscode/tasks.json"
    launch="$dest/.vscode/launch.json"
    jq empty "$tasks" "$launch" || {
        err "$profile: invalid JSON"
        continue
    }

    known="$(task --dir "$dest" --list-all --json | jq -r '.tasks[].name')"
    used="$({
        jq -r '.tasks[].args[0]' "$tasks"
        jq -r '.configurations[] | select(.command) | .command | sub("^task "; "")' "$launch"
    })"
    for name in $used; do
        grep -Fxq -- "$name" <<<"$known" || err "$profile: task '$name' is not in the rendered Taskfile"
    done

    node=no webapp=no astro=no python=no
    case "$profile" in
    web) node=yes astro=yes ;;
    webapp | meta) node=yes webapp=yes ;;
    iac) python=yes ;;
    full) node=yes astro=yes python=yes ;;
    esac

    expect "$profile" yes "$tasks" 'all(.tasks[]; .command == "task" and .args == [(.label | sub("^task "; ""))])'
    for name in check fix test verify security; do
        expect "$profile" yes "$tasks" "any(.tasks[]; .args == [\"$name\"])"
    done
    for name in dev build test:e2e; do
        expect "$profile" "$node" "$tasks" "any(.tasks[]; .args == [\"$name\"])"
    done
    expect "$profile" "$webapp" "$tasks" 'any(.tasks[]; .args == ["codegen"])'
    for name in dev test; do
        expect "$profile" "$node" "$launch" \
            "any(.configurations[]; .type == \"node-terminal\" and .command == \"task $name\")"
    done
    expect "$profile" "$astro" "$launch" 'any(.configurations[]; .type == "chrome")'
    expect "$profile" "$python" "$launch" 'any(.configurations[]; .type == "debugpy")'
    expect "$profile" yes "$launch" 'any(.configurations[]; .type == "node")'

    # One default per group, so "Run Build Task" and "Run Test Task" never ask.
    for kind in build test; do
        expect "$profile" yes "$tasks" \
            "[.tasks[] | select(.group | type == \"object\") | select(.group.kind == \"$kind\" and .group.isDefault)] | length == 1"
    done
done

# The root .vscode files are the general render (minimal has the same stack).
for file in tasks.json launch.json; do
    cmp -s "$work/minimal/.vscode/$file" "$repo_root/.vscode/$file" ||
        err "root .vscode/$file differs from the general render"
done
root_known="$(task --dir "$repo_root" --list-all --json | jq -r '.tasks[].name')"
for name in $(jq -r '.tasks[].args[0]' "$repo_root/.vscode/tasks.json"); do
    grep -Fxq -- "$name" <<<"$root_known" || err "root: task '$name' is not in the Taskfile"
done

[ "$fail" -eq 0 ] || exit 1
echo "test:vscode passed"
