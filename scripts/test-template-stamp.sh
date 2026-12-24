#!/usr/bin/env bash
# test-template-stamp.sh — offline test for scripts/template-test-stamp.sh. Run
# via `task test:template-stamp`.
#
# Everything happens in a scratch repository in which a stand-in replaces the
# template test: it counts its runs, can change files while it runs, and exits
# as told.
set -euo pipefail

exec </dev/null

repo="$(cd "$(dirname "$0")/.." && pwd)"

# Hooks export these; left set, every git below would use the calling
# repository. The user's git settings must not reach the fixture either.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
    GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR GIT_PREFIX \
    GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1

tmp="$(mktemp -d "${TMPDIR:-/tmp}/test-template-stamp.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
tmp="$(cd "$tmp" && pwd -P)"

fail() {
    echo "TEST FAIL: $*" >&2
    [ ! -f "$tmp/out" ] || sed 's/^/    | /' "$tmp/out" >&2
    exit 1
}

zero=0000000000000000000000000000000000000000
unknown=1111111111111111111111111111111111111111

# ── Fixture ─────────────────────────────────────────────────────────────────

fix="$tmp/repo"
stamps="$fix/.git/template-test-stamps"
export STAND_IN="$tmp/stand-in"
mkdir -p "$STAND_IN" "$fix/scripts"
git init -q "$fix"
git -C "$fix" symbolic-ref HEAD refs/heads/work
git -C "$fix" config user.name test
git -C "$fix" config user.email test@example.invalid
cp "$repo/scripts/template-test-stamp.sh" "$fix/scripts/"
cat >"$fix/scripts/test-template.sh" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"$STAND_IN/runs"
[ ! -f "$STAND_IN/during" ] || . "$STAND_IN/during"
exit "$(cat "$STAND_IN/status")"
EOF
chmod +x "$fix/scripts/test-template.sh" "$fix/scripts/template-test-stamp.sh"
echo ignored >"$fix/.gitignore"
echo one >"$fix/file"
git -C "$fix" add -A
git -C "$fix" commit -qm one

# Back to a clean checkout without stamps and a passing stand-in.
reset() {
    git -C "$fix" reset -q --hard
    git -C "$fix" clean -qfdx
    rm -rf "$stamps" "$STAND_IN/during"
    : >"$STAND_IN/runs"
    echo 0 >"$STAND_IN/status"
}

commit() { # commit CONTENT — a commit whose tree is new
    echo "$1" >"$fix/file"
    git -C "$fix" add -A
    git -C "$fix" commit -qm "$1"
}

tree() { git -C "$fix" rev-parse --verify "$1^{tree}"; }
line() { echo "refs/heads/work $1 refs/heads/work $zero"; }
head_line() { line "$(git -C "$fix" rev-parse HEAD)"; }
stamp_count() { find "$stamps" -type f 2>/dev/null | wc -l | tr -d ' '; }

rc=0
stamp() { # stamp [pre-push] — stdin is the caller's
    rc=0
    (cd "$fix" && ./scripts/template-test-stamp.sh "$@") >"$tmp/out" 2>&1 || rc=$?
}

ran() { # ran COUNT WHAT
    local got
    got="$(wc -l <"$STAND_IN/runs" | tr -d ' ')"
    [ "$got" -eq "$1" ] || fail "$2: the test ran $got time(s), expected $1"
}

# ── The task: record a pass ─────────────────────────────────────────────────

echo "==> a pass records the tree of a clean checkout, an ignored file aside"
reset
echo x >"$fix/ignored"
stamp
[ "$rc" -eq 0 ] || fail "a passing test must exit 0 (rc=$rc)"
[ "$(cat "$STAND_IN/runs")" = minimal ] || fail "the task must run the minimal profile once"
[ -f "$stamps/$(tree HEAD)" ] || fail "the tree of HEAD must be recorded"
[ "$(stamp_count)" -eq 1 ] || fail "one pass must record one tree"
[ -z "$(git -C "$fix" status --porcelain)" ] || fail "a stamp must not show up in git status"

echo "==> a failing test records nothing and keeps its exit status"
reset
echo 7 >"$STAND_IN/status"
stamp
[ "$rc" -eq 7 ] || fail "the exit status of the test must survive (rc=$rc)"
[ "$(stamp_count)" -eq 0 ] || fail "a failing test must not be recorded"

echo "==> files that change during the test record nothing"
reset
echo 'echo changed >file' >"$STAND_IN/during"
stamp
[ "$rc" -eq 0 ] || fail "a changed file must not fail a passing test (rc=$rc)"
[ "$(stamp_count)" -eq 0 ] || fail "neither tree was tested as a whole"
grep -q 'files changed during the test' "$tmp/out" || fail "the reason must be named"

echo "==> changed and untracked files count; the index and the object store stay as they are"
reset
echo staged >"$fix/file"
git -C "$fix" add file
echo working >"$fix/file"
echo new >"$fix/untracked"
cp "$fix/.git/index" "$tmp/index"
objects="$(find "$fix/.git/objects" -type f | sort)"
stamp
cmp -s "$fix/.git/index" "$tmp/index" || fail "the user's index changed"
[ "$(find "$fix/.git/objects" -type f | sort)" = "$objects" ] || fail "objects were added to the repository"
[ "$(cat "$fix/file")" = working ] && [ -f "$fix/untracked" ] || fail "the working files changed"
[ ! -e "$stamps/$(tree HEAD)" ] || fail "the tree of HEAD was not what the test saw"
git -C "$fix" add -A
git -C "$fix" commit -qm "what the test saw"
[ -f "$stamps/$(tree HEAD)" ] || fail "committing exactly the tested files must give the recorded tree"
head_line >"$tmp/lines"
stamp pre-push <"$tmp/lines"
ran 1 "test first, then commit and push"

echo "==> a change that git status hides, and Copier therefore misses, records nothing"
reset
git -C "$fix" config status.showUntrackedFiles no
echo new >"$fix/hidden"
stamp
git -C "$fix" config --unset status.showUntrackedFiles
[ "$rc" -eq 0 ] || fail "a hidden change must not fail a passing test (rc=$rc)"
[ "$(stamp_count)" -eq 0 ] || fail "Copier rendered HEAD without the hidden file"

echo "==> a stamp that cannot be written changes nothing but one line"
for status in 0 7; do
    reset
    echo "$status" >"$STAND_IN/status"
    echo "in the way" >"$stamps"
    stamp
    [ "$rc" -eq "$status" ] || fail "the exit status of the test must survive (rc=$rc, expected $status)"
    [ "$status" -ne 0 ] || [ "$(grep -c 'not recorded' "$tmp/out")" -eq 1 ] || fail "one line must say that nothing was recorded"
done

echo "==> only the newest stamps are kept"
reset
mkdir -p "$stamps"
i=10
while [ "$i" -lt 40 ]; do
    touch -t "2001010101.$i" "$stamps/old$i"
    i=$((i + 1))
done
stamp
[ "$(stamp_count)" -eq 20 ] || fail "20 stamps must stay, not $(stamp_count)"
[ -f "$stamps/$(tree HEAD)" ] && [ -f "$stamps/old39" ] || fail "the newest stamps must stay"
[ ! -e "$stamps/old10" ] || fail "the oldest stamp must go"

# ── The hook: skip a push that is already tested ────────────────────────────

echo "==> match: a recorded tree skips the test and names the tree in one line"
reset
stamp
ran 1 "the task"
head_line >"$tmp/lines"
stamp pre-push <"$tmp/lines"
[ "$rc" -eq 0 ] || fail "a skip must exit 0 (rc=$rc)"
ran 1 "a push of the recorded tree"
[ "$(wc -l <"$tmp/out" | tr -d ' ')" -eq 1 ] && grep -q "skipping.*$(tree HEAD)" "$tmp/out" || fail "one line must name the tree"

echo "==> match: another commit with the same tree, and a last line without a newline"
git -C "$fix" commit -q --allow-empty -m "same tree"
printf '%s' "$(head_line)" >"$tmp/lines"
stamp pre-push <"$tmp/lines"
ran 1 "a push of the same tree under another commit"

echo "==> the task itself never skips"
stamp <"$tmp/lines"
ran 2 "the task on a recorded tree"

echo "==> mismatch: a new tree runs the test and is recorded"
commit mismatch
head_line >"$tmp/lines"
stamp pre-push <"$tmp/lines"
ran 3 "a push of a new tree"
[ -f "$stamps/$(tree HEAD)" ] || fail "the hook must record its own pass"
stamp pre-push <"$tmp/lines"
ran 3 "the same push again"

echo "==> missing: without any stamp the test runs, and its failure stops the push"
reset
echo 7 >"$STAND_IN/status"
stamp pre-push <"$tmp/lines"
ran 1 "a push without any stamp"
[ "$rc" -eq 7 ] || fail "the hook must fail with the test (rc=$rc)"

echo "==> two pushed commits need two recorded trees"
reset
stamp
known="$(head_line)"
older="$(line "$(git -C "$fix" rev-parse HEAD~1)")"
printf '%s\n%s\n' "$known" "$older" >"$tmp/lines"
stamp pre-push <"$tmp/lines"
ran 2 "the second of two trees is unknown"
printf '%s\n%s\n' "$older" "$known" >"$tmp/lines"
stamp pre-push <"$tmp/lines"
ran 3 "the first of two trees is unknown"
: >"$stamps/$(tree HEAD~1)"
stamp pre-push <"$tmp/lines"
ran 3 "both trees are recorded"

echo "==> a deletion pushes no commit"
reset
stamp
deletion="(delete) $zero refs/heads/gone $unknown"
echo "$deletion" >"$tmp/lines"
stamp pre-push <"$tmp/lines"
ran 2 "a deletion only"
printf '%s\n%s\n' "$deletion" "$known" >"$tmp/lines"
stamp pre-push <"$tmp/lines"
ran 2 "a deletion beside a recorded tree"

echo "==> no lines, or a line that cannot be read, run the test"
reset
stamp
stamp pre-push </dev/null
ran 2 "no lines on stdin"
# A regression here waits for ever, so bound it without relying on `timeout`.
# Job control gives it a process group of its own, which can be ended whole.
set -m
stamp pre-push <&- &
closed=$!
set +m
i=0
while kill -0 "$closed" 2>/dev/null; do
    [ "$i" -lt 100 ] || {
        kill -- "-$closed"
        fail "a closed stdin blocks the hook"
    }
    i=$((i + 1))
    sleep 0.1
done
ran 3 "a closed stdin"
n=3
head="$(git -C "$fix" rev-parse HEAD)"
for bad in "nonsense" "" "refs/heads/work $head" "refs/heads/work HEAD refs/heads/work $zero" \
    "refs/heads/work $head refs/heads/work $zero extra" "$(line "$unknown")"; do
    printf '%s\n%s\n' "$known" "$bad" >"$tmp/lines"
    stamp pre-push <"$tmp/lines"
    n=$((n + 1))
    ran "$n" "an unreadable line '$bad'"
done

# ── Worktrees and the environment of a hook ─────────────────────────────────

echo "==> a real push from a linked worktree uses the stamps of the main checkout"
reset
stamp
git init -q --bare "$tmp/remote"
git -C "$fix" worktree add -q -b lane "$tmp/lane" HEAD
mkdir -p "$fix/.git/hooks"
cat >"$fix/.git/hooks/pre-push" <<'EOF'
#!/bin/sh
echo "GIT_DIR=${GIT_DIR:-}" >"$STAND_IN/hook-env"
exec ./scripts/template-test-stamp.sh pre-push
EOF
chmod +x "$fix/.git/hooks/pre-push"
git -C "$tmp/lane" push -q "$tmp/remote" lane >"$tmp/out" 2>&1 || fail "the push failed"
ran 1 "a push of the tree the main checkout tested"
grep -q 'GIT_DIR=.*/worktrees/lane' "$STAND_IN/hook-env" || fail "git no longer exports GIT_DIR here, so this case proves nothing"
echo lane >"$tmp/lane/file"
git -C "$tmp/lane" commit -qam lane
cp "$fix/.git/worktrees/lane/index" "$tmp/index"
git -C "$tmp/lane" push -q "$tmp/remote" lane >"$tmp/out" 2>&1 || fail "the push failed"
ran 2 "a push of a new tree from the worktree"
[ -f "$stamps/$(tree lane)" ] || fail "the worktree must record in the common git directory"
cmp -s "$fix/.git/worktrees/lane/index" "$tmp/index" || fail "the index of the worktree changed"
rm "$fix/.git/hooks/pre-push"

echo "==> the variables a hook exports do not redirect the stamp"
git init -q "$tmp/other"
export GIT_DIR="$tmp/other/.git" GIT_WORK_TREE="$tmp/other" GIT_INDEX_FILE="$tmp/other/.git/index"
rm -rf "$stamps"
stamp
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
[ -f "$stamps/$(tree HEAD)" ] || fail "the stamp of this repository is missing"
[ ! -e "$tmp/other/.git/index" ] && [ ! -e "$tmp/other/.git/template-test-stamps" ] || fail "another repository was written to"

echo "==> two tests at the same time both record"
reset
(cd "$fix" && exec ./scripts/template-test-stamp.sh) >"$tmp/out" 2>&1 &
first=$!
(cd "$tmp/lane" && exec ./scripts/template-test-stamp.sh) >"$tmp/out.lane" 2>&1 &
second=$!
wait "$first" || fail "the first test failed"
wait "$second" || fail "the second test failed"
[ -f "$stamps/$(tree HEAD)" ] && [ -f "$stamps/$(tree lane)" ] || fail "both trees must be recorded"

# ── Wiring ──────────────────────────────────────────────────────────────────

echo "==> the hook passes its lines on, and scans for secrets on every push"
# step KEY — the lines of one pre-push command, without comments.
step() {
    awk -v key="$1" '
        /^[^ #]/ { hook = ($0 == "pre-push:"); next }
        hook && /^    [^ #]/ { on = ($0 == "    " key ":"); next }
        hook && on && !/^ *#/ && NF { sub(/^ +/, ""); print }' "$repo/lefthook.yml"
}
[ "$(step secrets)" = "run: task security:secrets" ] || fail "the secret scan must run on every push, without a condition"
[ "$(step template | sort)" = "$(printf '%s\n' "run: task test:template:pre-push" "use_stdin: true")" ] || fail "the template step must hand git's lines to test:template:pre-push"
# body TASK — the commands of one Taskfile task.
body() {
    awk -v key="  $1:" '$0 == key { on = 1; next } on && /^  [^ ]/ { exit } on && /^      - / { sub(/^ +- /, ""); print }' "$repo/Taskfile.yml"
}
[ "$(body test:template:minimal)" = "./scripts/template-test-stamp.sh" ] || fail "test:template:minimal must record its passes"
[ "$(body test:template:pre-push)" = "./scripts/template-test-stamp.sh pre-push" ] || fail "test:template:pre-push must call the wrapper in hook mode"

rm -f "$tmp/out"
echo "template-test-stamp.sh: PASS"
