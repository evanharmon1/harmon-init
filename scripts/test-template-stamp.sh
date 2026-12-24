#!/usr/bin/env bash
# test-template-stamp.sh — offline test for scripts/template-test-stamp.sh. Run
# via `task test:template-stamp`.
#
# Everything happens in a scratch repository in which a stand-in replaces the
# template test: it notes the tree of the files it is given, can change files
# while it runs, and exits as told.
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"

# Neither a calling hook's variables nor the user's git settings may reach the
# fixture.
unset CDPATH $(git rev-parse --local-env-vars)
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1

tmp="$(mktemp -d "${TMPDIR:-/tmp}/test-template-stamp.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
tmp="$(cd "$tmp" && pwd -P)"

fail() {
    echo "TEST FAIL: $*" >&2
    [ ! -f "$tmp/out" ] || sed 's/^/    | /' "$tmp/out" >&2
    exit 1
}

# ── Fixture ─────────────────────────────────────────────────────────────────

export FIX="$tmp/repo" STAND_IN="$tmp/stand-in"
stamps="$FIX/.git/template-test-stamps"
mkdir -p "$STAND_IN" "$FIX/scripts" "$tmp/scratch"
export TMPDIR="$tmp/scratch"
git init -q "$FIX"
git -C "$FIX" symbolic-ref HEAD refs/heads/work
git -C "$FIX" config user.name test
git -C "$FIX" config user.email test@example.invalid
cp "$repo/scripts/template-test-stamp.sh" "$FIX/scripts/"
cat >"$FIX/scripts/test-template.sh" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"$STAND_IN/runs"
cd "$(dirname "$0")/.." || exit 1 # the real test finds its files like this
[ ! -f "$STAND_IN/during" ] || . "$STAND_IN/during"
git status --porcelain >"$STAND_IN/dirty"
rm -f "$STAND_IN/index"
GIT_INDEX_FILE="$STAND_IN/index" git add -Af .
GIT_INDEX_FILE="$STAND_IN/index" git write-tree >"$STAND_IN/tested"
exit "$(cat "$STAND_IN/status")"
EOF
chmod +x "$FIX/scripts/test-template.sh" "$FIX/scripts/template-test-stamp.sh"
echo ignored >"$FIX/.gitignore"
echo one >"$FIX/file"
echo one >"$FIX/other"
echo one >"$FIX/deleted"
git -C "$FIX" add -A
git -C "$FIX" commit -qm one

# Back to a clean checkout without records and a passing stand-in.
reset() {
    git -C "$FIX" reset -q --hard
    git -C "$FIX" clean -qfdx
    rm -rf "$stamps" "$STAND_IN/during"
    : >"$STAND_IN/runs"
    echo 0 >"$STAND_IN/status"
}

tree() { git -C "$FIX" rev-parse --verify "$1^{tree}"; }
stamp_count() { find "$stamps" -type f 2>/dev/null | wc -l | tr -d ' '; }

rc=0
stamp() { # stamp [pre-push] — not from the root, which the script must find
    rc=0
    (cd "$FIX/scripts" && ./template-test-stamp.sh "$@") >"$tmp/out" 2>&1 || rc=$?
    [ -z "$(ls -A "$tmp/scratch")" ] || fail "a scratch directory stayed behind"
}

ran() { # ran COUNT WHAT
    local got
    got="$(wc -l <"$STAND_IN/runs" | tr -d ' ')"
    [ "$got" -eq "$1" ] || fail "$2: the test ran $got time(s), expected $1"
}

# ── What is tested and recorded ─────────────────────────────────────────────

echo "==> the tested files are the working files, and exactly their tree is recorded"
reset
echo staged >"$FIX/file"
git -C "$FIX" add file
echo working >"$FIX/file"
echo new >"$FIX/untracked"
echo secret >"$FIX/ignored"
rm "$FIX/deleted"
printf 'ignored\nother\n' >"$FIX/.gitignore" # `other` stays tracked
cp "$FIX/.git/index" "$tmp/index"
objects="$(find "$FIX/.git/objects" -type f | sort)"
stamp
[ "$rc" -eq 0 ] || fail "a passing test must exit 0 (rc=$rc)"
[ "$(cat "$STAND_IN/runs")" = minimal ] || fail "the minimal profile must run once"
[ "$(ls "$stamps")" = "$(cat "$STAND_IN/tested")" ] || fail "the record must name the tree of the tested files"
[ ! -s "$STAND_IN/dirty" ] || fail "Copier must find a clean checkout, or it takes files of its own choice"
cmp -s "$FIX/.git/index" "$tmp/index" || fail "the user's index changed"
[ "$(find "$FIX/.git/objects" -type f | sort)" = "$objects" ] || fail "objects were added to the repository"
git -C "$FIX" add -A
git -C "$FIX" commit -qm "what the test saw"
[ -f "$stamps/$(tree HEAD)" ] || fail "committing the working files must give the recorded tree"
stamp pre-push
ran 1 "test first, then commit and push"

echo "==> when git status shows nothing, HEAD is tested, as Copier renders it"
head_tested() { # head_tested WHAT
    [ -z "$(git -C "$FIX" status --porcelain)" ] || fail "$1: git status is not clean, so this case proves nothing"
    stamp
    [ "$(cat "$STAND_IN/tested")" = "$(tree HEAD)" ] || fail "$1: other files than HEAD's were tested"
}
reset
git -C "$FIX" sparse-checkout set --no-cone '/*' '!/other'
[ ! -e "$FIX/other" ] || fail "the sparse checkout left nothing out"
head_tested "a sparse checkout"
git -C "$FIX" sparse-checkout disable
reset
echo hidden >"$FIX/.git/info/exclude"
echo draft >"$FIX/hidden"
head_tested "a file hidden by .git/info/exclude"
: >"$FIX/.git/info/exclude"
reset
ln -s file "$FIX/link"
git -C "$FIX" add link
git -C "$FIX" commit -qm link
git -C "$FIX" config core.symlinks false
rm "$FIX/link"
git -C "$FIX" checkout -q -- link
[ ! -L "$FIX/link" ] || fail "core.symlinks=false still gave a symbolic link"
head_tested "a symbolic link as a plain file"
git -C "$FIX" config --unset core.symlinks
reset
git -C "$FIX" config status.showUntrackedFiles no
echo forgotten >"$FIX/needed"
echo '[ -e needed ] || echo 7 >"$STAND_IN/status"' >"$STAND_IN/during"
head_tested "a needed file that is hidden and not committed"
[ "$rc" -eq 7 ] || fail "HEAD lacks the needed file, so its test must fail (rc=$rc)"
git -C "$FIX" config --unset status.showUntrackedFiles

echo "==> an edit during the test is not part of it"
reset
echo 'echo edited >"$FIX/file"' >"$STAND_IN/during"
stamp
[ "$(ls "$stamps")" = "$(tree HEAD)" ] || fail "the files from before the edit were tested"
stamp pre-push
ran 2 "a push of the edited files"

echo "==> a failure keeps its exit status and removes an earlier record"
reset
stamp
echo 7 >"$STAND_IN/status"
stamp
[ "$rc" -eq 7 ] || fail "the exit status of the test must survive (rc=$rc)"
[ "$(stamp_count)" -eq 0 ] || fail "files that failed must not count as passed"

echo "==> without a snapshot the working files are tested and nothing is recorded"
for status in 0 7; do
    reset
    echo "$status" >"$STAND_IN/status"
    TMPDIR="$tmp/missing" stamp pre-push
    ran 1 "no snapshot"
    [ "$rc" -eq "$status" ] || fail "the exit status of the test must survive (rc=$rc, expected $status)"
    [ "$(stamp_count)" -eq 0 ] && grep -q 'no snapshot possible' "$tmp/out" || fail "one line must say that nothing is recorded"
done

echo "==> a record that cannot be written does not fail the test"
reset
echo "in the way" >"$stamps"
stamp
[ "$rc" -eq 0 ] && grep -q 'not recorded' "$tmp/out" || fail "one line must say so, with exit 0 (rc=$rc)"

echo "==> only the newest records are kept"
reset
mkdir -p "$stamps"
i=10
while [ "$i" -lt 40 ]; do
    touch -t "2001010101.$i" "$stamps/old$i"
    i=$((i + 1))
done
stamp
[ "$(stamp_count)" -eq 20 ] || fail "20 records must stay, not $(stamp_count)"
[ -f "$stamps/$(tree HEAD)" ] && [ -f "$stamps/old39" ] || fail "the newest records must stay"

# ── The hook ────────────────────────────────────────────────────────────────

echo "==> missing: without a record the test runs, and its failure stops the push"
reset
echo 7 >"$STAND_IN/status"
stamp pre-push
ran 1 "no record"
[ "$rc" -eq 7 ] || fail "the hook must fail with the test (rc=$rc)"

echo "==> match: one line names the tree, and only the hook skips"
reset
stamp pre-push
stamp pre-push
ran 1 "the same files again"
[ "$rc" -eq 0 ] || fail "a skip must exit 0 (rc=$rc)"
[ "$(wc -l <"$tmp/out" | tr -d ' ')" -eq 1 ] && grep -q "skipping.*$(tree HEAD)" "$tmp/out" || fail "one line must name the tree"
stamp
ran 2 "the task on recorded files"

echo "==> mismatch: other files run the test"
echo two >"$FIX/file"
stamp pre-push
ran 3 "changed files"

echo "==> a linked worktree shares the records, also in a real push"
reset
stamp
git init -q --bare "$tmp/remote"
git -C "$FIX" worktree add -q -b lane "$tmp/lane" HEAD
mkdir -p "$FIX/.git/hooks"
printf '#!/bin/sh\nexec ./scripts/template-test-stamp.sh pre-push\n' >"$FIX/.git/hooks/pre-push"
chmod +x "$FIX/.git/hooks/pre-push"
git -C "$tmp/lane" push -q "$tmp/remote" lane >"$tmp/out" 2>&1 || fail "the push failed"
ran 1 "a push of the files the main checkout tested"
grep -q "skipping.*$(tree HEAD)" "$tmp/out" || fail "the hook did not run in the push"
rm "$FIX/.git/hooks/pre-push"

echo "==> variables of a hook and CDPATH do not redirect anything"
git init -q "$tmp/other"
mkdir -p "$tmp/other/scripts"
rm -rf "$stamps"
(
    export CDPATH="$tmp/other" GIT_DIR="$tmp/other/.git" GIT_WORK_TREE="$tmp/other" \
        GIT_INDEX_FILE="$tmp/other/index" GIT_OBJECT_DIRECTORY="$tmp/other/objects"
    cd "$FIX" >/dev/null && bash scripts/template-test-stamp.sh
) >"$tmp/out" 2>&1 || fail "the test must pass"
[ -f "$stamps/$(tree HEAD)" ] || fail "the record of this repository is missing"
[ ! -e "$tmp/other/index" ] && [ ! -e "$tmp/other/objects" ] || fail "another repository was written to"

# ── Wiring ──────────────────────────────────────────────────────────────────

echo "==> the hook scans for secrets and checks the skills on every push"
cat >"$tmp/expected" <<'EOF'
pre-push:
  parallel: true
  commands:
    secrets:
      run: task security:secrets
    skills-drift:
      run: task verify:skills:offline
    template:
      run: task test:template:pre-push
EOF
awk '/^[^ #]/ { on = ($0 == "pre-push:") } on && NF && !/^ *#/' "$repo/lefthook.yml" >"$tmp/out"
diff "$tmp/expected" "$tmp/out" >/dev/null || fail "the pre-push block of lefthook.yml is not the expected one"

# body TASK — the commands of one Taskfile task.
body() {
    awk -v key="  $1:" '$0 == key { on = 1; next } on && /^  [^ ]/ { exit } on && /^      - / { sub(/^ +- /, ""); print }' "$repo/Taskfile.yml"
}
[ "$(body test:template:minimal)" = "./scripts/template-test-stamp.sh" ] || fail "test:template:minimal must record its passes"
[ "$(body test:template:pre-push)" = "./scripts/template-test-stamp.sh pre-push" ] || fail "test:template:pre-push must call the script in hook mode"

echo "template-test-stamp.sh: PASS"
