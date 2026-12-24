#!/usr/bin/env bash
# template-test-stamp.sh — run the minimal template test and remember the tree
# it passed on, so that a push of the same tree does not repeat it (#1653).
#
# Usage: ./scripts/template-test-stamp.sh            run the test, record a pass
#        ./scripts/template-test-stamp.sh pre-push   the same, but skip the test
#            when the tree of every pushed commit is recorded; reads the lines
#            git gives a pre-push hook on stdin
#
# A record is a file named after the tree, in template-test-stamps/ under the
# common git directory, so linked worktrees share it. It says nothing about
# tools or dependencies that changed since; CI runs every profile on the pushed
# head.
#
# Recording is a convenience: when it fails, one line says so and the exit
# status stays that of the test. Hence no `set -e`.
set -u

# A git hook exports these, and they would redirect every git command below.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
    GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR GIT_PREFIX

keep=20

mode="${1:-run}"
case "$mode" in
run | pre-push) ;;
*)
    echo "usage: $0 [pre-push]" >&2
    exit 2
    ;;
esac

# With stdin closed, the pipe of a command substitution would become stdin, and
# reading git's lines would wait for ever.
{ true 9<&0; } 2>/dev/null || exec </dev/null

root="$(cd "$(dirname "$0")/.." && pwd)" || exit 1
cd "$root" || exit 1

scratch=""
trap '[ -z "$scratch" ] || rm -rf "$scratch"' EXIT

note() {
    echo "template-test-stamp: $*"
}

# In a linked worktree .git is a file, so ask git for the shared directory.
stamp_dir() {
    local common
    common="$(git rev-parse --git-common-dir 2>/dev/null)" || return 1
    common="$(cd "$common" 2>/dev/null && pwd)" || return 1
    echo "$common/template-test-stamps"
}

# Print the trees of the pushed commits when every one of them is recorded.
# Anything unclear fails, and the caller then runs the test.
recorded_push() {
    local dir local_ref local_oid remote_ref remote_oid extra tree trees=""
    local oid='^([0-9a-f]{40}|[0-9a-f]{64})$'
    [ ! -t 0 ] || return 1
    dir="$(stamp_dir)" || return 1
    while read -r local_ref local_oid remote_ref remote_oid extra || [ -n "$local_ref" ]; do
        [[ "$local_oid" =~ $oid && "$remote_oid" =~ $oid && -z "$extra" ]] || return 1
        # All zeros is a deletion, which pushes no commit.
        case "$local_oid" in *[!0]*) ;; *) continue ;; esac
        tree="$(git rev-parse --verify --quiet "$local_oid^{tree}" 2>/dev/null)" || return 1
        [ -f "$dir/$tree" ] || return 1
        trees="$trees $tree"
    done
    [ -n "$trees" ] || return 1
    echo "${trees# }"
}

# Print the tree of the working files as Copier sees them: like Copier, clone
# the repository and add the real files there. The index and the new objects
# are the clone's, so the user's stay as they are.
files_tree() {
    local clone="$scratch/clone" tree
    rm -rf "$clone"
    git clone --quiet --shared --no-checkout -- "$root" "$clone" || return 1
    git --git-dir="$clone/.git" --work-tree="$root" read-tree HEAD || return 1
    git --git-dir="$clone/.git" --work-tree="$root" add -A || return 1
    tree="$(git --git-dir="$clone/.git" --work-tree="$root" write-tree)" || return 1
    # Copier adds the files only when `git status` reports a change. Settings
    # such as status.showUntrackedFiles=no hide one, and Copier then renders
    # HEAD instead of the files.
    if [ -z "$(git --no-optional-locks status --porcelain)" ]; then
        [ "$tree" = "$(git rev-parse --verify 'HEAD^{tree}')" ] || return 1
    fi
    echo "$tree"
}

# Two tests may finish at the same time: each writes its own file, and removing
# one that is already gone is no error.
save() {
    local dir old
    dir="$(stamp_dir)" || return 1
    mkdir -p "$dir" || return 1
    : >"$dir/$1" || return 1
    # The names are tree hashes, so parsing ls is safe here.
    ls -t "$dir" | tail -n "+$((keep + 1))" | while IFS= read -r old; do
        rm -f "${dir:?}/$old"
    done
    return 0
}

if [ "$mode" = pre-push ] && trees="$(recorded_push)"; then
    note "skipping the template test, it already passed on tree $trees"
    exit 0
fi

before=""
if scratch="$(mktemp -d "${TMPDIR:-/tmp}/template-test-stamp.XXXXXX" 2>/dev/null)"; then
    before="$(files_tree 2>/dev/null)" || before=""
fi

"$root/scripts/test-template.sh" minimal
status=$?
[ "$status" -eq 0 ] || exit "$status"

if [ -z "$before" ]; then
    note "pass not recorded, the tree of the working files could not be determined"
elif [ "$(files_tree 2>/dev/null)" != "$before" ]; then
    note "pass not recorded, files changed during the test"
elif save "$before" 2>/dev/null; then
    note "recorded a pass on tree $before"
else
    note "pass not recorded, the git directory could not be written"
fi
exit 0
