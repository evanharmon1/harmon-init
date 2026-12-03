#!/usr/bin/env bash
# test-yamllint-config.sh — behavioral fixtures for the two yamllint configs
# (the root .yamllint and the template/.yamllint every generated repo ships).
#
# `lint:yaml` runs `yamllint .` over the working tree, so whatever sits on disk
# is linted unless the config ignores it. Dev-flow tooling keeps untracked YAML
# run records under .git/, which CI checkouts never have: linting them failed
# local verify on a clean tree while CI stayed green (#2151). Each config must
# skip a malformed file under .git/ and still fail a malformed tracked file.
#
# Portable across macOS bash 3.2 and Linux.
set -euo pipefail

cd "$(dirname "$0")/.."
project_root=$(pwd)

command -v yamllint >/dev/null 2>&1 || {
    echo "test-yamllint-config: yamllint is not installed" >&2
    exit 1
}

tmp=$(mktemp -d "${TMPDIR:-/tmp}/yamllint-config.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

pass=0
fail=0

# expect <name> <want: clean|dirty> <config> <setup-fn> — builds a fresh fixture
# repository, runs `yamllint -c <config> .` inside it as lint:yaml does, and
# compares the outcome. A malformed file is YAML without a final newline.
expect() {
    name=$1
    want=$2
    config=$3
    setup=$4
    dir="$tmp/$pass-$fail"
    rm -rf "$dir"
    mkdir -p "$dir"
    git -C "$dir" init -q
    printf 'ok: 1\n' >"$dir/valid.yaml"
    "$setup" "$dir"
    git -C "$dir" add -A
    got=clean
    (cd "$dir" && yamllint -c "$project_root/$config" .) >"$tmp/out" 2>&1 || got=dirty
    if [ "$got" = "$want" ]; then
        pass=$((pass + 1))
        echo "  ok: $name"
    else
        fail=$((fail + 1))
        echo "  FAIL: $name (want $want, got $got)" >&2
        sed 's/^/    /' "$tmp/out" >&2
    fi
    return 0
}

untracked_git_record() {
    mkdir -p "$1/.git/dev-flow-v2/run"
    printf 'decision: kept' >"$1/.git/dev-flow-v2/run/decisions.yaml"
}

tracked_malformed() {
    printf 'decision: kept' >"$1/broken.yaml"
}

for config in .yamllint template/.yamllint; do
    echo "==> $config"
    expect "$config: a malformed record under .git/ is not linted" clean "$config" untracked_git_record
    expect "$config: a malformed tracked file still fails" dirty "$config" tracked_malformed
done

echo "test-yamllint-config: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
