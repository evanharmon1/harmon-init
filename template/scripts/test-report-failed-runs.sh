#!/usr/bin/env bash
# Offline test of scripts/report-failed-runs.sh and of the workflow that runs
# it. A fake `gh` answers from one JSON file (the "world", in the shape of
# recorded GitHub API answers) and applies the writes to it, so whole sequences
# of failures and recoveries run without a network.
# Must stay portable to bash 3.2 and BSD tools.
# shellcheck disable=SC2016 # jq programs and workflow expressions are literal
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/test-report-failed-runs.XXXXXX")"
trap 'rm -rf "$work"' EXIT
passed=0
case_name=start

fail() {
    echo "TEST FAIL: ${case_name}: $*" >&2
    [ ! -s "$work/output" ] || sed 's/^/    output: /' "$work/output" >&2
    exit 1
}

pass() { passed=$((passed + 1)); }

# ── The watched list and the workflow file ───────────────────────────

# must_watch FILE — every workflow with a schedule, the build, and the
# devcontainer build, whose result is a required check.
must_watch() {
    case "${1##*/}" in
    build.yml | build.yml.jinja | *devcontainer-build.yml*) return 0 ;;
    esac
    grep -Eq '^[[:space:]]+(-[[:space:]]+)?cron:' "$1"
}

# workflow_name FILE — a workflow without a `name:` is known by its path.
workflow_name() {
    local name
    name="$(sed -n 's/^name:[[:space:]]*//p' "$1" | sed -n '1{s/[[:space:]]*$//;s/^"\(.*\)"$/\1/;s/^'\''\(.*\)'\''$/\1/;p;}')"
    echo "${name:-.github/workflows/${1##*/}}"
}

# unwatched TREE — prints each workflow of TREE that must be watched and is not.
unwatched() {
    local file name watched
    watched="$("$1/scripts/report-failed-runs.sh" --watched)"
    for file in "$1"/.github/workflows/*.yml "$1"/.github/workflows/*.yaml; do
        [ -f "$file" ] || continue
        must_watch "$file" || continue
        name="$(workflow_name "$file")"
        grep -Fxq -- "$name" <<<"$watched" || echo "$name"
    done
}

workflow="$repo/.github/workflows/report-failed-runs.yml"

case_name="every unattended workflow is watched"
missing="$(unwatched "$repo")"
[ -z "$missing" ] ||
    fail "add these to the workflows: list of .github/workflows/report-failed-runs.yml: $(tr '\n' ',' <<<"$missing")"
pass

# Only the template repository has template/. There, a name in the list must be
# rendered under exactly the condition that renders its workflow file.
template="$repo/template/.github/workflows"
if [ -d "$template" ]; then
    case_name="the template's list follows the conditions of its workflow files"
    checked=0
    for file in "$template"/*.jinja; do
        must_watch "$file" || continue
        entry="      - \"$(workflow_name "$file")\""
        base="${file##*/}"
        case "$base" in
        '[% if '*) expected="${base%%\%\]*}%]
$entry
[% endif %]" found="$(grep -Fx -B1 -A1 -- "$entry" "$template/report-failed-runs.yml.jinja" || true)" ;;
        *) expected="    workflows:
$entry" found="$(grep -Fx -B1 -- "$entry" "$template/report-failed-runs.yml.jinja" || true)" ;;
        esac
        [ "$found" = "$expected" ] || fail "$base needs: $expected"
        checked=$((checked + 1))
    done
    [ "$checked" -gt 1 ] || fail "it found no template workflow to compare"
    pass
fi

case_name="the workflow holds only what it needs"
permissions="$(awk '/^permissions:/ { on = 1; next } on && /^[^ #]/ { exit } on && NF { print $1 $2 }' "$workflow" | sort | tr '\n' ' ')"
[ "$permissions" = "actions:read contents:read issues:write " ] || fail "permissions are: $permissions"
[ "$(grep -c 'permissions:' "$workflow")" = 1 ] || fail "a job sets permissions of its own"
! grep -q 'secrets\.' "$workflow" || fail "it uses a stored secret"
grep -Eq '^ +GH_TOKEN: \$\{\{ github\.token \}\}$' "$workflow" || fail "it does not use GITHUB_TOKEN"
pass

case_name="the workflow runs trusted code on derived state"
grep -Eq '^ +ref: \$\{\{ github\.event\.repository\.default_branch \}\}$' "$workflow" || fail "the checkout is not the default branch"
grep -Eq '^    branches: \[main\]$' "$workflow" || fail "pull request branches start it"
grep -Eq '^    types: \[completed\]$' "$workflow" || fail "it does not wait for the result"
grep -Eq '^  cancel-in-progress: false$' "$workflow" || fail "a newer event can cancel a write"
[ "$(grep -E '^ +(- )?run:' "$workflow" | sed 's/^ *//')" = "run: ./scripts/report-failed-runs.sh" ] || fail "a run step holds more than the script"
! grep -Eq '^ +if:' "$workflow" || fail "a skipped run could replace a waiting one"
grep -Eq '^ +MENTION: "[^"]+"$' "$workflow" || fail "nobody is mentioned"
pass

# ── The fake GitHub ──────────────────────────────────────────────────

tree="$work/tree"
mkdir -p "$work/bin" "$tree/scripts" "$tree/.github/workflows"
cp "$repo/scripts/report-failed-runs.sh" "$tree/scripts/"
cat >"$tree/.github/workflows/report-failed-runs.yml" <<'EOF'
name: Report Failed Runs
on:
  workflow_run:
    types: [completed]
    workflows:
      # a comment, and every way to write a name
      - "Build & Validate"
      - 'Nightly' # trailing comment

      - Weekly scan # trailing comment
jobs:
  other:
    steps:
      - not a workflow name
EOF

case_name="the watched list is read"
[ "$("$tree/scripts/report-failed-runs.sh" --watched)" = "Build & Validate
Nightly
Weekly scan" ] || fail "read: $("$tree/scripts/report-failed-runs.sh" --watched)"
pass

case_name="a missing scheduled workflow or build is found"
printf 'name: "Nightly"\non:\n  schedule:\n    - cron: "1 1 * * *"\n' >"$tree/.github/workflows/nightly.yml"
printf 'name: Build & Validate\non: push\n' >"$tree/.github/workflows/build.yml"
printf 'name: Unscheduled\non: push\n# - cron: "1 1 * * *"\n' >"$tree/.github/workflows/unscheduled.yml"
[ -z "$(unwatched "$tree")" ] || fail "false alarm: $(unwatched "$tree")"
printf 'name: Forgotten\non:\n  schedule:\n    - cron: "1 1 * * *"\n' >"$tree/.github/workflows/forgotten.yml"
printf 'on:\n  schedule:\n    - cron: "1 1 * * *"\n' >"$tree/.github/workflows/nameless.yaml"
printf 'name: Renamed build\non: push\n' >"$tree/.github/workflows/build.yml"
[ "$(unwatched "$tree")" = "Renamed build
Forgotten
.github/workflows/nameless.yaml" ] || fail "found: $(unwatched "$tree")"
pass

# FAKE_FAIL and FAKE_GARBLE are patterns over "METHOD path": the first makes
# the call fail, the second makes it succeed with the FAKE_ANSWER text.
cat >"$work/bin/gh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
[ "$1" = api ] || exit 64
shift
method=GET path="" input="" branch="" page=1 per_page=30
while [ "$#" -gt 0 ]; do
    case "$1" in
    --method) method="$2"; shift ;;
    --input) input="$2"; shift ;;
    --paginate) ;;
    -f)
        case "$2" in
        branch=*) branch="${2#branch=}" ;;
        page=*) page="${2#page=}" ;;
        per_page=*) per_page="${2#per_page=}" ;;
        *) echo "fake gh: unknown field $2" >&2; exit 64 ;;
        esac
        shift
        ;;
    -*) echo "fake gh: unknown option $1" >&2; exit 64 ;;
    *) path="$1" ;;
    esac
    shift
done
path="${path#repos/acme/site/}"
path="${path%%\?*}"
if [ -n "${FAKE_FAIL:-}" ] && [[ "$method $path" =~ $FAKE_FAIL ]]; then
    # A read may fail on a later page, after a good-looking answer.
    [ "$method" = GET ] || exit 1
    trap 'exit 1' EXIT
fi
if [ -n "${FAKE_GARBLE:-}" ] && [[ "$method $path" =~ $FAKE_GARBLE ]]; then
    printf '%s' "$FAKE_ANSWER"
    exit 0
fi
ask() { jq -e "$@" "$WORLD"; }
change() {
    jq "$@" "$WORLD" >"$WORLD.new"
    mv "$WORLD.new" "$WORLD"
}
[ "$method" = GET ] || echo "$method $path" >>"$WORLD.writes"
case "$method $path" in
"GET actions/workflows") ask '{total_count: (.workflows | length), workflows}' ;;
"GET actions/workflows/"*/runs)
    id="${path#actions/workflows/}"
    ask --argjson id "${id%/runs}" --arg branch "$branch" --argjson page "$page" --argjson size "$per_page" '
        .lagging as $lagging | .hidden as $hidden
        | [.runs[] | select(.workflow_id == $id and .head_branch == $branch)
            | select(.id as $r | $hidden | index($r) | not)
            | if (.id as $r | $lagging | index($r)) then .status = "in_progress" | .conclusion = null else . end]
        | sort_by(-.run_number)
        | {total_count: length, workflow_runs: .[(($page - 1) * $size):($page * $size)]}' ;;
"GET actions/runs/"*/attempts/*/jobs)
    key="${path#actions/runs/}"
    ask --arg key "${key%/jobs}" '{jobs: (.jobs[$key] // [
        {name: "changes", conclusion: "success"}, {name: "e2e", conclusion: "skipped"},
        {name: "verify", conclusion: "failure"}])}' ;;
"GET actions/runs/"*/attempts/*) ask --arg key "${path#actions/runs/}" '.attempts[$key]' ;;
"GET actions/runs/"*) ask --argjson id "${path#actions/runs/}" '.runs[] | select(.id == $id)' ;;
"GET issues") ask '[.issues[] | select(.state == "open")]' ;;
"POST issues")
    change --slurpfile new "$input" '.issues += [{number: (.issues | length + 1), state: "open",
        user: {login: "github-actions[bot]", type: "Bot"}} + $new[0]]' ;;
"POST issues/"*/comments) change --slurpfile new "$input" '.comments += [$new[0].body]' ;;
"PATCH issues/"*)
    change --slurpfile new "$input" --argjson n "${path#issues/}" \
        '.issues |= map(if .number == $n then . + $new[0] else . end)' ;;
*) echo "fake gh: unexpected call: $method $path" >&2; exit 64 ;;
esac
EOF
chmod +x "$work/bin/gh"
export WORLD="$work/world"

edit() {
    jq "$@" "$WORLD" >"$WORLD.edit"
    mv "$WORLD.edit" "$WORLD"
}

# begin NAME — a fresh repository: three watched workflows and an unwatched one.
begin() {
    case_name="$1"
    : >"$work/output"
    jq -n '{runs: [], attempts: {}, jobs: {}, issues: [], comments: [], hidden: [], lagging: [], workflows: [
        {id: 11, name: "Build & Validate", path: ".github/workflows/build.yml", state: "active"},
        {id: 12, name: "Nightly", path: ".github/workflows/nightly.yml", state: "active"},
        {id: 13, name: "Weekly scan", path: ".github/workflows/weekly.yml", state: "active"},
        {id: 14, name: "Unwatched", path: ".github/workflows/unwatched.yml", state: "active"}]}' >"$WORLD"
}

# add_run ID WORKFLOW EVENT CONCLUSION [JQ] — a finished run; the ID is also its
# number, so a higher ID is newer. JQ changes the run object.
add_run() {
    edit --argjson id "$1" --argjson wf "$2" --arg event "$3" --arg conclusion "$4" "
        .runs += [{id: \$id, workflow_id: \$wf, run_number: \$id, run_attempt: 1, event: \$event,
            status: \"completed\", conclusion: \$conclusion, head_branch: \"main\",
            head_sha: (\"c0ffee\" + (\"0000000000000000000000000000000000\" + (\$id | tostring) | .[-34:])),
            repository: {id: 1, full_name: \"acme/site\"},
            head_repository: {id: 1, full_name: \"acme/site\"}} | ${5:-.}]"
}

# report [RUN_ID] — one event. Its exit status is in $status.
report() {
    : >"$WORLD.writes"
    status=0
    PATH="$work/bin:$PATH" GITHUB_REPOSITORY=acme/site GITHUB_SERVER_URL=https://github.example \
        DEFAULT_BRANCH="${BRANCH:-main}" MENTION=owner RUN_ID="${1:-}" \
        "$tree/scripts/report-failed-runs.sh" >"$work/output" 2>&1 || status=$?
}

# writes EXPECTED... — the last report succeeded with exactly these writes.
writes() {
    local expected=""
    [ "$status" = 0 ] || fail "exit status $status"
    [ "$#" = 0 ] || expected="$(printf '%s\n' "$@")"
    [ "$(cat "$WORLD.writes")" = "$expected" ] || fail "wrote: [$(tr '\n' ';' <"$WORLD.writes")], expected: [$*]"
}

refused() {
    [ "$status" != 0 ] || fail "it did not fail"
    [ ! -s "$WORLD.writes" ] || fail "it wrote: $(tr '\n' ';' <"$WORLD.writes")"
}

body() { jq -r ".issues[${1:-0}].body" "$WORLD"; }
last_comment() { jq -r '.comments[-1]' "$WORLD"; }
has() { grep -Fq -- "$2" <<<"$1" || fail "missing [$2] in: $1"; }
lacks() { ! grep -Fq -- "$2" <<<"$1" || fail "unwanted [$2] in: $1"; }

# ── One story: two workflows fail and recover ────────────────────────

begin "nothing fails"
add_run 1 11 push success
report 1
writes
pass

case_name="a failed push build opens the issue"
add_run 2 11 push failure
report 2
writes "POST issues"
has "$(body)" "@owner"
has "$(body)" "Build & Validate"
has "$(body)" "https://github.example/acme/site/actions/runs/2)"
has "$(body)" "https://github.example/acme/site/commit/c0ffee0000000000000000000000000000000002"
has "$(body)" "failed jobs: \`verify\`"
lacks "$(body)" "changes"
lacks "$(body)" "Nightly"
pass

case_name="the same event twice writes nothing"
report 2
writes
pass

case_name="a repeated failure updates the body without a comment"
add_run 3 11 push failure
report 3
writes "PATCH issues/1"
has "$(body)" "actions/runs/3)"
lacks "$(body)" "actions/runs/2)"
pass

case_name="a second workflow comments once and joins the body"
add_run 4 12 schedule failure
report 4
writes "POST issues/1/comments" "PATCH issues/1"
has "$(last_comment)" "@owner"
has "$(last_comment)" "Nightly"
has "$(last_comment)" "actions/runs/4)"
lacks "$(last_comment)" "Build & Validate"
has "$(body)" "Build & Validate"
has "$(body)" "Nightly"
report 4
writes
pass

case_name="one recovery updates the body only"
add_run 5 11 push success
report 5
writes "PATCH issues/1"
has "$(body)" "## Recovered"
has "$(body)" "passed in [run 5]"
add_run 6 11 push success
report 6
writes # a later success is no news
pass

case_name="failing again after a recovery comments again"
add_run 7 11 push failure
report 7
writes "POST issues/1/comments" "PATCH issues/1"
has "$(last_comment)" "actions/runs/7)"
lacks "$(body)" "## Recovered"
pass

case_name="the last recovery comments and closes"
add_run 8 11 push success
report 8
writes "PATCH issues/1"
add_run 9 12 schedule success
report 9
writes "POST issues/1/comments" "PATCH issues/1"
has "$(last_comment)" "@owner"
has "$(last_comment)" "actions/runs/8)"
has "$(last_comment)" "actions/runs/9)"
[ "$(jq -r '.issues[0] | .state + " " + .state_reason' "$WORLD")" = "closed completed" ] || fail "the issue is not closed"
lacks "$(body)" "## Failing"
report 9
writes
pass

case_name="the next failure opens a new issue"
add_run 10 12 schedule failure
report 10
writes "POST issues"
[ "$(jq '.issues | length' "$WORLD")" = 2 ] || fail "no second issue"
pass

begin "a lost event is made up by any later one"
add_run 1 11 push failure
add_run 2 12 schedule failure
add_run 3 13 schedule success
report 3
writes "POST issues"
has "$(body)" "actions/runs/1)"
has "$(body)" "actions/runs/2)"
pass

# ── Which runs count ─────────────────────────────────────────────────

for event in push schedule repository_dispatch workflow_dispatch; do
    begin "a failed $event run counts"
    add_run 1 11 "$event" failure
    report 1
    writes "POST issues"
    pass
done

for event in pull_request pull_request_target merge_group issues workflow_run; do
    begin "a $event run never counts"
    add_run 1 11 "$event" failure
    report 1
    writes
    pass
done

for other in '.head_repository = {id: 2, full_name: "stranger/site"}' '.head_repository = null'; do
    begin "a fork's branch named like the default branch: $other"
    add_run 1 11 push failure "$other"
    report 1
    writes
    add_run 2 11 push failure
    add_run 3 11 push success "$other" # nor may it hide a failure
    report 3
    writes "POST issues"
    has "$(body)" "actions/runs/2)"
    pass
done

begin "another branch never counts"
add_run 1 11 push failure '.head_branch = "feature"'
report 1
writes
pass

begin "a hostile branch name is data"
add_run 1 11 push failure ".head_branch = \"main\\\"; touch $work/pwned; \$(touch $work/pwned) #\""
report 1
writes
[ ! -e "$work/pwned" ] || fail "a branch name was executed"
pass

begin "a default branch with special characters"
add_run 1 11 push failure '.head_branch = "rel/1&x=\"2"'
BRANCH='rel/1&x="2' report 1
writes "POST issues"
has "$(body)" "\`rel/1&x=\"2\`"
pass

begin "an unwatched workflow never counts"
add_run 1 14 schedule failure
report
writes
pass

for conclusion in cancelled skipped neutral action_required stale; do
    begin "a $conclusion run says nothing"
    add_run 1 11 push "$conclusion"
    report 1
    writes
    add_run 2 11 push failure
    report 2
    writes "POST issues"
    add_run 3 11 push "$conclusion"
    report 3
    writes
    pass
done

for conclusion in timed_out startup_failure; do
    begin "a $conclusion run fails"
    add_run 1 11 push "$conclusion"
    edit '.jobs["1/attempts/1"] = []'
    report 1
    writes "POST issues"
    has "$(body)" "failed before a job could"
    pass
done

begin "a run that failed on a cancelled job names it"
add_run 1 11 push failure
edit '.jobs["1/attempts/1"] = [{name: "macos", conclusion: "cancelled"}, {name: "lint", conclusion: "success"}]'
report 1
writes "POST issues"
has "$(body)" "failed jobs: \`macos\` (cancelled)"
lacks "$(body)" "lint"
pass

begin "an older run that finishes late decides nothing"
add_run 1 11 push failure
add_run 2 11 push success
report 1
writes
pass

begin "a run in progress decides nothing yet"
add_run 1 11 push failure
report 1
writes "POST issues"
add_run 2 11 push success '.status = "in_progress" | .conclusion = null'
report 1
writes
pass

for rerun in '.status = "in_progress" | .conclusion = null' '.conclusion = "cancelled"'; do
    begin "a re-run without a result keeps the failure: $rerun"
    add_run 1 11 push success
    add_run 2 11 push failure
    report 2
    writes "POST issues"
    edit ".attempts[\"2/attempts/1\"] = .runs[1] | .runs[1].run_attempt = 2 | .runs[1] |= ($rerun)"
    report 1
    writes
    edit '.runs[1].status = "completed" | .runs[1].conclusion = "success"'
    report 2
    writes "POST issues/1/comments" "PATCH issues/1"
    pass
done

begin "the triggering run is seen while the list lags"
add_run 1 11 push success
add_run 2 11 push failure
edit '.hidden = [2]'
report 2
writes "POST issues"
begin "the triggering run is current while the list lags"
add_run 1 11 push success
add_run 2 11 push failure
edit '.lagging = [2]'
report 2
writes "POST issues"
pass

begin "runs that do not count cannot push the result out of sight"
add_run 1 11 push failure
edit '.runs += [range(2; 252) as $n | .runs[0] | .id = $n | .run_number = $n | .event = "pull_request"
    | .conclusion = "success" | .head_repository.id = 2]'
report 1
writes "POST issues"
has "$(body)" "actions/runs/1)"
edit '.runs += [range(252; 1002) as $n | .runs[1] | .id = $n | .run_number = $n]'
report 1
refused
pass

# ── Failed and unreadable answers ────────────────────────────────────

# The issue is open and nothing fails any more: a misread answer would close it.
broken_world() {
    begin "$1"
    add_run 1 12 schedule failure
    report 1
    writes "POST issues"
    edit '.runs[0].conclusion = "success"'
    add_run 2 11 push failure
    edit '.attempts["2/attempts/1"] = .runs[1] | .runs[1].run_attempt = 2 | .runs[1].status = "in_progress" | .runs[1].conclusion = null'
}

for call in 'actions/workflows$' 'actions/runs/1$' 'workflows/12/runs$' 'attempts/1$' 'jobs$' 'issues$'; do
    broken_world "a failed read of $call changes nothing"
    FAKE_FAIL="^GET .*$call" report 1
    refused
    for answer in '' '{"message": "Not Found"}' '{"workflows": [' '[{"id": 1}, null' 'null' '<html>'; do
        case_name="an unreadable answer from $call changes nothing: $answer"
        FAKE_GARBLE="^GET .*$call" FAKE_ANSWER="$answer" report 1
        refused
    done
    pass
done

broken_world "GitHub knows none of the watched workflows"
edit '.workflows |= map(select(.id == 14))'
report 1
refused
pass

begin "a workflow that GitHub does not know yet is not failing"
edit '.workflows |= map(select(.id == 11))'
add_run 1 11 push success
report 1
writes
pass

begin "a failed comment is repeated, not lost"
add_run 1 11 push failure
report 1
writes "POST issues"
add_run 2 12 schedule failure
FAKE_FAIL='^POST .*comments$' report 2
[ "$status" != 0 ] || fail "a failed write passed"
[ ! -s "$WORLD.writes" ] || fail "the body was changed without the message"
report 2
writes "POST issues/1/comments" "PATCH issues/1"
FAKE_FAIL='^PATCH' report 2
writes
pass

# ── The issue itself ─────────────────────────────────────────────────

begin "only the bot's own marked issue is the rolling issue"
add_run 1 11 push failure
report 1
writes "POST issues"
edit '.issues[0] as $own | .issues = [
    ($own | .user = {login: "stranger", type: "User"}),
    ($own | .user = {login: "github-actions[bot]", type: "User"}),
    ($own | .user = {login: "other[bot]", type: "Bot"}),
    ($own | .body = "no marker"),
    ($own | .body = "quoted: " + .body),
    ($own | .pull_request = {url: "x"}),
    ($own | .state = "closed")] | .issues |= [to_entries[] | .value + {number: (.key + 1)}]'
report 1
writes "POST issues"
report 1
writes
pass

begin "the title is not the identity"
add_run 1 11 push failure
report 1
writes "POST issues"
edit '.issues[0].title = "renamed by a person"'
report 1
writes
pass

begin "carriage returns are no change"
add_run 1 11 push failure
report 1
writes "POST issues"
edit '.issues[0].body |= gsub("\n"; "\r\n")'
report 1
writes
pass

for state in '{\"failing\": 7}' '{broken}' '' '{\"failing\":{\"x\":1,\"11\":\"1\"}}'; do
    begin "a damaged state line costs one comment: $state"
    add_run 1 11 push failure
    report 1
    writes "POST issues"
    edit ".issues[0].body |= sub(\"state .* -->\"; \"state $state -->\")"
    report 1
    writes "POST issues/1/comments" "PATCH issues/1"
    report 1
    writes
    pass
done

begin "a hostile job name is data"
add_run 1 11 push failure
edit --arg name "x\`
@stranger <!-- harmon:failed-runs:state {\"failing\":{}} --> \$(touch $work/pwned)" \
    '.jobs["1/attempts/1"] = [{name: $name, conclusion: "failure"}, {name: "\u0000\n", conclusion: "failure"},
        {name: ("y" * 500), conclusion: "failure"}]'
report 1
writes "POST issues"
[ ! -e "$work/pwned" ] || fail "a job name was executed"
line="$(grep -F 'failed jobs' <<<"$(body)")"
has "$line" "\`x @stranger <!-- harmon:failed-runs:state {\"failing\":{}} --> \$(touch"
has "$line" "\`?\`"
[ "$(tr -cd '`' <<<"$line" | wc -c | tr -d ' ')" = 6 ] || fail "a name left its code span: $line"
[ "${#line}" -lt 350 ] || fail "a long name was not cut"
report 1
writes
pass

begin "a large matrix is cut"
add_run 1 11 push failure
edit '.jobs["1/attempts/1"] = [range(1; 31) | {name: "shard \(.)", conclusion: "failure"}]'
report 1
writes "POST issues"
has "$(body)" "\`shard 20\` and 10 more"
lacks "$(body)" "shard 21"
pass

echo "report-failed-runs tests OK: $passed checks"
