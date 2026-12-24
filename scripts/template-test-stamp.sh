#!/usr/bin/env bash
# template-test-stamp.sh — run the minimal template test on a snapshot of the
# working files and remember the snapshot's tree, so that a push does not
# repeat the test on exactly the same files (#1653).
#
# Usage: ./scripts/template-test-stamp.sh            run the test
#        ./scripts/template-test-stamp.sh pre-push   the same, but skip the test
#            when it already passed on the files it would test now
#
# A record is a file named after the tree, in template-test-stamps/ under the
# common git directory, so linked worktrees share it. It says nothing about
# tools or dependencies that changed since; CI runs every profile on a pull
# request from this repository.
#
# No `set -e`: a record that cannot be written must not fail a passing test.
set -u

# A git hook points git at the calling repository; CDPATH would redirect `cd`.
unset CDPATH $(git rev-parse --local-env-vars)

cd "$(dirname "$0")/.." || exit 1
root="$PWD"
keep=20

scratch=""
trap '[ -z "$scratch" ] || rm -rf "$scratch"' EXIT

note() {
    echo "template-test-stamp: $*"
}

# Commit the working files, without ignored ones, in a scratch clone and check
# them out there. The user's index, objects and files stay as they are.
# When `git status` shows nothing, take HEAD alone, as Copier does: the clone
# does not know the settings that hide a difference in the user's repository,
# such as a sparse checkout or .git/info/exclude.
snapshot() {
    local changes commit
    records="$(git rev-parse --git-common-dir)/template-test-stamps" &&
        scratch="$(mktemp -d "${TMPDIR:-/tmp}/template-test-stamp.XXXXXX")" &&
        files="$scratch/files" &&
        changes="$(git --no-optional-locks status --porcelain)" &&
        git clone --quiet --shared --no-checkout -- "$root" "$files" &&
        git -C "$files" read-tree HEAD &&
        { [ -z "$changes" ] || git --git-dir="$files/.git" --work-tree="$root" add -A; } &&
        tree="$(git -C "$files" write-tree)" &&
        commit="$(git -C "$files" -c user.name=snapshot -c user.email=snapshot@localhost \
            commit-tree "$tree" -p HEAD -m snapshot)" &&
        git -C "$files" reset --quiet --hard "$commit"
}

record() {
    mkdir -p "$records" && : >"$records/$tree" || return 1
    # The names are tree hashes, so parsing ls is safe here.
    ls -t "$records" | tail -n "+$((keep + 1))" | while IFS= read -r old; do
        rm -f "$records/$old"
    done
}

if ! snapshot 2>/dev/null; then
    note "no snapshot possible; testing the working files, a pass is not recorded"
    ./scripts/test-template.sh minimal
    exit
fi

if [ "${1:-}" = pre-push ] && [ -f "$records/$tree" ]; then
    note "skipping the template test, it already passed on tree $tree"
    exit 0
fi

(cd "$files" && ./scripts/test-template.sh minimal)
status=$?
if [ "$status" -ne 0 ]; then
    rm -f "$records/$tree"
elif record 2>/dev/null; then
    note "recorded a pass on tree $tree"
else
    note "pass not recorded, the git directory could not be written"
fi
exit "$status"
