#!/usr/bin/env bash
# report-failed-runs.sh — keep one rolling issue about unattended workflow runs
# that fail on the default branch.
#
# Run by .github/workflows/report-failed-runs.yml after every finished run of a
# watched workflow. The event only says "look again": each call derives the
# whole state from the API, so a lost, late or repeated event does no harm.
#
# A run counts when its event is push, schedule, repository_dispatch or
# workflow_dispatch, its branch is the default branch, and it comes from this
# repository (a fork may name its branch like the default branch). The newest
# counted run that failed or succeeded decides its workflow; a cancelled or
# skipped run says nothing. Everything is read and checked before anything is
# written: a failed read ends the script with nothing changed.
#
# Only a new issue or a comment notifies people, so a comment is written when a
# workflow starts to fail and when the last one recovers, never for a repeat.
#
# Usage: report-failed-runs.sh            derive the state and write the issue
#        report-failed-runs.sh --watched  print the watched workflow names
#
# Environment: GH_TOKEN (issues: write, actions: read), GITHUB_REPOSITORY,
# GITHUB_SERVER_URL, DEFAULT_BRANCH, MENTION (a user or org/team, without the
# @), RUN_ID (the run that triggered this one, optional).
#
# Names, branches and titles from the API are data: they reach jq as values and
# are rendered inside code spans. Must stay portable to bash 3.2 and BSD tools.
set -euo pipefail
cd "$(dirname "$0")/.."

workflow_file=.github/workflows/report-failed-runs.yml
author='github-actions[bot]'
marker='<!-- harmon:failed-runs -->'
title='(ci): Unattended workflow runs are failing on the default branch'
page_size=100
max_pages=10 # GitHub returns at most 1,000 runs for a filtered list

die() {
    echo "::error title=report-failed-runs::$*" >&2
    exit 1
}

# The `workflows:` list of the reporting workflow is the only watched list.
watched() {
    awk '
        /^[[:space:]]*(#|$)/ { next }
        /^    workflows:[[:space:]]*$/ { on = 1; next }
        on && /^[[:space:]]+- / {
            sub(/^[[:space:]]+- +/, "")
            if (sub(/^"/, "")) sub(/"[[:space:]]*(#.*)?$/, "")
            else if (sub(/^\047/, "")) sub(/\047[[:space:]]*(#.*)?$/, "")
            else { sub(/[[:space:]]+#.*$/, ""); sub(/[[:space:]]+$/, "") }
            print
            next
        }
        on { exit }
    ' "$workflow_file"
}

if [ "${1:-}" = --watched ]; then
    watched
    exit 0
fi

for required in GITHUB_REPOSITORY GITHUB_SERVER_URL DEFAULT_BRANCH MENTION; do
    [ -n "${!required:-}" ] || die "$required is required"
done
repo="$GITHUB_REPOSITORY"

work="$(mktemp -d "${TMPDIR:-/tmp}/report-failed-runs.XXXXXX")"
trap 'rm -rf "$work"' EXIT

# read_json OUT CHECK ARGS... — GET into OUT, then require CHECK, a jq
# condition over the array of returned documents (one per page).
read_json() {
    local out="$1" check="$2"
    shift 2
    gh api --method GET "$@" >"$out" </dev/null || die "could not read the GitHub API ($*); nothing was changed"
    jq -s -e "length > 0 and ($check)" "$out" >/dev/null 2>&1 ||
        die "unexpected answer from the GitHub API ($*); nothing was changed"
}

run_check='(.id | type) == "number" and (.workflow_id | type) == "number"
    and (.run_number | type) == "number" and (.run_attempt | type) == "number"
    and (.event | type) == "string" and has("conclusion")'

# ── Read ─────────────────────────────────────────────────────────────

watched >"$work/names"
[ -s "$work/names" ] || die "$workflow_file lists no watched workflow"
read_json "$work/workflows" 'all(.[]; (.workflows | type) == "array")' \
    --paginate "repos/$repo/actions/workflows?per_page=$page_size"
jq -s -c --rawfile names "$work/names" '
    [.[].workflows[]] as $all
    | [($names | split("\n")[] | select(. != "")) as $name
        | $all[] | select(.name == $name) | {id, name}]
' "$work/workflows" >"$work/watched"
jq -r '.[].id' "$work/watched" >"$work/ids"
# The run that started this script belongs to a watched workflow, so an empty
# match means the answer is wrong, not that nothing fails.
[ -s "$work/ids" ] || die "GitHub knows none of the watched workflows; nothing was changed"

# The run list may lag behind the event that started this script, so the
# triggering run is read on its own and merged into its workflow's list.
echo null >"$work/event"
if [ -n "${RUN_ID:-}" ]; then
    read_json "$work/event" ".[0] | $run_check" "repos/$repo/actions/runs/$RUN_ID"
fi

# newest_result WORKFLOW_ID — sets state (failing, passing or none), run,
# attempt and sha from the newest counted run that failed or succeeded.
newest_result() {
    local page=1 conclusion
    while [ "$page" -le "$max_pages" ]; do
        read_json "$work/runs" \
            ".[0].workflow_runs | type == \"array\" and all(.[]; $run_check)" \
            "repos/$repo/actions/workflows/$1/runs" \
            -f "branch=$DEFAULT_BRANCH" -f "per_page=$page_size" -f "page=$page"
        jq -r --slurpfile event "$work/event" --arg branch "$DEFAULT_BRANCH" \
            --argjson workflow "$1" --argjson page "$page" '
            $event[0] as $e
            | .workflow_runs
            | if $e == null or $e.workflow_id != $workflow then .
              elif any(.[]; .id == $e.id) then map(if .id == $e.id then $e else . end)
              elif $page == 1 and all(.[]; .run_number < $e.run_number) then [$e] + .
              else . end
            | sort_by(-.run_number)[]
            | select(.event == "push" or .event == "schedule"
                or .event == "repository_dispatch" or .event == "workflow_dispatch")
            | select(.head_branch == $branch)
            | select(.repository.id != null and .head_repository.id == .repository.id)
            # A run without a result yet has no conclusion.
            | [.id, .run_attempt, .conclusion // "none", .head_sha // "none"]
            | @tsv
        ' "$work/runs" >"$work/counted"
        while IFS=$'\t' read -r run attempt conclusion sha; do
            while :; do
                case "$conclusion" in
                failure | timed_out | startup_failure)
                    state=failing
                    return
                    ;;
                success)
                    state=passing
                    return
                    ;;
                esac
                # An attempt that is still running, or was cancelled, leaves
                # the attempt before it in force. Otherwise re-running a failed
                # run would look like a recovery.
                [ "$attempt" -gt 1 ] || break
                attempt=$((attempt - 1))
                read_json "$work/attempt" ".[0] | $run_check" \
                    "repos/$repo/actions/runs/$run/attempts/$attempt"
                conclusion="$(jq -r '.conclusion // "none"' "$work/attempt")"
            done
        done <"$work/counted"
        if [ "$(jq '.workflow_runs | length' "$work/runs")" -lt "$page_size" ]; then
            state=none run=0 attempt=0 sha=none
            return
        fi
        page=$((page + 1))
    done
    die "workflow $1 has no deciding run among its newest $((max_pages * page_size)); nothing was changed"
}

: >"$work/results"
while IFS= read -r id; do
    newest_result "$id"
    echo '{"jobs": []}' >"$work/jobs"
    if [ "$state" = failing ]; then
        read_json "$work/jobs" 'all(.[]; (.jobs | type) == "array")' \
            --paginate "repos/$repo/actions/runs/$run/attempts/$attempt/jobs?per_page=$page_size"
    fi
    # GitHub fails a run whose job it cancelled itself (no runner, for
    # example), so a run without a failed job names its cancelled ones.
    jq -s -c --argjson id "$id" --arg state "$state" --argjson run "$run" --arg sha "$sha" '
        [.[].jobs[] | {name: (.name // "" | tostring), conclusion}]
        | (map(select(.conclusion == "failure" or .conclusion == "timed_out"))) as $failed
        | {id: $id, state: $state, run: $run, sha: $sha, jobs:
            (if $failed != [] then $failed else map(select(.conclusion == "cancelled")) end)}
    ' "$work/jobs" >>"$work/results"
done <"$work/ids"

read_json "$work/issues" 'all(.[]; type == "array")' \
    --paginate "repos/$repo/issues?state=open&creator=github-actions%5Bbot%5D&per_page=$page_size"

# ── Decide ───────────────────────────────────────────────────────────

# The issue is ours only by marker and author, never by its title. Its state
# line holds numbers only; a damaged one reads as empty and costs at most one
# repeated comment.
jq -n --slurpfile pages "$work/issues" --slurpfile watched "$work/watched" \
    --slurpfile results "$work/results" \
    --arg author "$author" --arg marker "$marker" --arg title "$title" \
    --arg mention "$MENTION" --arg branch "$DEFAULT_BRANCH" \
    --arg base "$GITHUB_SERVER_URL/$repo" --arg source "$workflow_file" '
    def code: gsub("[\\p{C}`]+"; " ") | .[0:100] | "`" + (if test("[^ ]") then . else "?" end) + "`";
    def numbers: if type == "object"
        then with_entries(select((.key | test("^[0-9]+$")) and (.value | type) == "number"))
        else {} end;
    def run_link: "[run \(.run)](\($base)/actions/runs/\(.run))";
    def job_list:
        if .jobs == [] then "none (the run failed before a job could)"
        else (.jobs[0:20] | map((.name | code) + (if .conclusion == "failure" then "" else " (\(.conclusion))" end)) | join(", "))
            + (if (.jobs | length) > 20 then " and \((.jobs | length) - 20) more" else "" end)
        end;
    def failing_line:
        "- \(.name | code): \(run_link) at commit [\(.sha[0:12] | code)](\($base)/commit/\(.sha))\n"
        + "  - failed jobs: \(job_list)";
    def recovered_line: "- \(.name | code): "
        + (if .run == 0 then "no failed run is left" else "passed in \(run_link)" end);
    def section($heading; lines): if length == 0 then "" else "\n## \($heading)\n\n" + (map(lines) | join("\n")) + "\n" end;
    def state_of: map({key: (.id | tostring), value: .run}) | from_entries;

    ($watched[0] | map({key: (.id | tostring), value: .name}) | from_entries) as $names
    | ($results | map(. + {key: (.id | tostring)} | . + {name: $names[.key]})) as $now
    | ([$pages[][]
        | select(.user.login == $author and .user.type == "Bot" and .pull_request == null)
        | select((.body // "") | startswith($marker))]
        | sort_by(.number) | .[0]) as $issue
    | (($issue.body // "") | gsub("\r"; "")) as $old
    | ([$old | match("<!-- harmon:failed-runs:state (\\{[^>]*\\}) -->").captures[0].string][0] // "{}"
        | try fromjson catch {}) as $stored
    | ($stored.failing | numbers) as $was_failing
    | ($stored.recovered | numbers) as $was_recovered
    | ($now | map(select(.state == "failing"))) as $failing
    | ($now | map(select(.state != "failing")
        | select($was_failing[.key] != null or $was_recovered[.key] != null)
        | .run = ($was_recovered[.key] // .run))) as $recovered
    | ($failing | map(select($was_failing[.key] == null))) as $new
    | {failing: ($failing | state_of), recovered: ($recovered | state_of)} as $state
    | ($marker + "\n<!-- harmon:failed-runs:state \($state | tojson) -->\n"
        + "@\($mention): this issue tracks workflows that run unattended on \($branch | code).\n"
        + ($failing | section("Failing"; failing_line))
        + ($recovered | section("Recovered"; recovered_line))
        + "\nThe body is rewritten by \($source | code) after every watched run. The issue closes itself"
        + " when nothing in it fails any more. Comments are never touched.\n") as $body
    | {
        number: $issue.number,
        failing: ($failing | length),
        new: ($new | length),
        changed: (($old | sub("\n+$"; "")) != ($body | sub("\n+$"; ""))),
        create: {title: $title, body: $body},
        update: {body: $body},
        close: {state: "closed", state_reason: "completed", body: $body},
        started: {body: "@\($mention): started to fail on \($branch | code):\n\n\($new | map(failing_line) | join("\n"))\n"},
        finished: {body: ("@\($mention): no watched workflow fails on \($branch | code) any more.\n"
            + ($recovered | if length == 0 then "" else "\n" + (map(recovered_line) | join("\n")) + "\n" end))}
    }
' >"$work/plan" || die "could not derive the state; nothing was changed"

# ── Write ────────────────────────────────────────────────────────────

# send METHOD PATH KEY — the plan's KEY object is the request body.
send() {
    jq -c ".$3" "$work/plan" >"$work/payload"
    gh api --method "$1" "$2" --input "$work/payload" >/dev/null || die "could not write the rolling issue ($1 $2)"
}

number="$(jq -r '.number // ""' "$work/plan")"
failing="$(jq -r .failing "$work/plan")"
if [ -z "$number" ] && [ "$failing" -eq 0 ]; then
    echo "No watched workflow is failing."
elif [ -z "$number" ]; then
    send POST "repos/$repo/issues" create
    echo "Opened the rolling issue: $failing failing."
elif [ "$failing" -eq 0 ]; then
    # Comments go first: if the second call fails, the next event repeats the
    # message instead of losing it.
    send POST "repos/$repo/issues/$number/comments" finished
    send PATCH "repos/$repo/issues/$number" close
    echo "Closed #$number: nothing fails any more."
else
    if [ "$(jq -r .new "$work/plan")" -gt 0 ]; then
        send POST "repos/$repo/issues/$number/comments" started
    fi
    if [ "$(jq -r .changed "$work/plan")" = true ]; then
        send PATCH "repos/$repo/issues/$number" update
    fi
    echo "#$number is current: $failing failing."
fi
