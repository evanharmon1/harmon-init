#!/usr/bin/env bash
# Exercise the workflows' actual shell blocks against offline GitHub fixtures.
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d "${TMPDIR:-/tmp}/workflow-automation.XXXXXX")
trap 'rm -rf "$scratch"' EXIT

fail() {
    echo "FAIL: $*" >&2
    [ ! -f "$scratch/log" ] || cat "$scratch/log" >&2
    exit 1
}

extract_step() {
    awk -v step="$2" '
        index($0, "      - name: " step) == 1 { found = 1; next }
        found && /^        run: \|$/ { body = 1; next }
        body && /^          / { print substr($0, 11); next }
        body && /^$/ { print; next }
        body { exit }
    ' "$1" >"$3"
    [ -s "$3" ] || fail "missing shell step: $2"
}

if [ -f .github/workflows/project-automation.yml ]; then
    extract_step .github/workflows/project-automation.yml 'Resolve target status and update project' "$scratch/project.sh"
    mkdir "$scratch/bin"
    cat >"$scratch/bin/gh" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
if [ "$1 $2" = 'pr list' ]; then
    cat "$FIXTURES/prs.json"
    exit 0
fi
if [ "$1 $2" = 'pr view' ]; then
    echo "${REVIEW_FIXTURE:-APPROVED}"
    exit 0
fi
if [ "$1" = api ] && [[ "$2" == repos/*/actions/runs* ]]; then
    cat "$FIXTURES/runs.json"
    exit 0
fi
if [ "$1" = api ] && [[ "$*" == *" repos/owner/current/pulls/7/commits"* ]]; then
    # One JSON array per page. Only --paginate reads past the first, and a
    # failure on a later page still prints the earlier ones.
    cat "$FIXTURES/commits1.json"
    if [ "${COMMITS_FIXTURE:-}" = unreadable ]; then echo 'gh: HTTP 502' >&2; exit 1; fi
    case " $* " in *' --paginate '*) cat "$FIXTURES/commits2.json" ;; esac
    exit 0
fi
query=''
after=''
for arg in "$@"; do
    case "$arg" in
    query=*) query=${arg#query=} ;;
    after=*) after=${arg#after=} ;;
    esac
done
case "$query" in
*'items(first:100'*)
    # GraphQL only returns fields actually requested by the workflow.
    case "$query" in *'repository{nameWithOwner}'*) ;; *) echo 'Repository identity missing from query' >&2; exit 1 ;; esac
    echo "$after" >>"$FIXTURES/pages"
    if [ -n "$after" ]; then cat "$FIXTURES/page2.json"; else cat "$FIXTURES/page1.json"; fi
    ;;
*'fields(first:20)'*) cat "$FIXTURES/fields.json" ;;
*'updateProjectV2ItemFieldValue'*)
    case " $* " in *" i=${WRITE_FAILS:-none} "*) echo 'gh: HTTP 502' >&2; exit 1 ;; esac
    printf '%s\n' "$@" >>"$FIXTURES/mutations" ;;
*) echo "Unexpected gh call: $*" >&2; exit 1 ;;
esac
STUB
    # Linux runners must catch the BSD grep failure seen on macOS too.
    # Keep ordinary grep behavior for assertions, but reject GNU PCRE flags.
    export WORKFLOW_TEST_GREP
    WORKFLOW_TEST_GREP=$(command -v grep)
    cat >"$scratch/bin/grep" <<'STUB'
#!/usr/bin/env bash
for arg in "$@"; do
    case "$arg" in
    --) break ;;
    -*P* | --perl-regexp) echo 'grep: invalid option -- P (BSD fixture)' >&2; exit 2 ;;
    esac
done
exec "$WORKFLOW_TEST_GREP" "$@"
STUB
    chmod +x "$scratch/bin/gh" "$scratch/bin/grep"
    export PATH="$scratch/bin:$PATH" FIXTURES="$scratch"
    if printf 'x\n' | grep -P x >/dev/null 2>&1; then
        fail 'BSD grep fixture did not reject -P'
    fi
    export GITHUB_REPOSITORY=owner/current ORG_PROJECT_ID=P1
    export EVENT_NAME=pull_request ACTION=opened MERGED=false
    export BRANCH_PR=claude/issue-42 BRANCH_WF=claude/issue-42 SHA_WF=current
    export PR_BODY='' PR_NUMBER=7
    cat >"$scratch/page1.json" <<'JSON'
{"data":{"node":{"items":{"pageInfo":{"hasNextPage":true,"endCursor":"next"},"nodes":[{"id":"WRONG","content":{"number":42,"repository":{"nameWithOwner":"owner/other"}}},{"id":"DRAFT","content":null}]}}}}
JSON
    cat >"$scratch/page2.json" <<'JSON'
{"data":{"node":{"items":{"pageInfo":{"hasNextPage":false,"endCursor":null},"nodes":[{"id":"RIGHT","content":{"number":42,"repository":{"nameWithOwner":"owner/current"}}}]}}}}
JSON
    cat >"$scratch/fields.json" <<'JSON'
{"data":{"node":{"fields":{"nodes":[{"id":"STATUS","name":"Status","options":[{"id":"verifying","name":"Verifying"},{"id":"review","name":"In Review"},{"id":"ready","name":"Ready to Merge"},{"id":"done","name":"Done"}]}]}}}}
JSON
    cat >"$scratch/runs.json" <<'JSON'
{"workflow_runs":[{"name":"Build & Validate","status":"completed","conclusion":"success"}]}
JSON
    live_pr() {
        jq -n --arg sha "$1" --arg state "$2" --arg review "$3" \
            '[{headRefOid:$sha,state:$state,reviewDecision:$review,body:"Closes #42",isCrossRepository:false}]' >"$scratch/prs.json"
    }
    run_project() {
        : >"$scratch/mutations"
        : >"$scratch/pages"
        bash "$scratch/project.sh" >"$scratch/log" 2>&1 || fail 'project step failed'
        if [ "$1" = none ]; then
            [ ! -s "$scratch/mutations" ] || fail 'unexpected project mutation'
        else
            grep -qx 'i=RIGHT' "$scratch/mutations" || fail 'wrong repository issue selected'
            grep -qx "v=$1" "$scratch/mutations" || fail "expected status $1"
            [ "$(grep -c '^i=' "$scratch/mutations")" = 1 ] || fail 'ambiguous item mutation'
        fi
    }
    run_project verifying
    grep -qx next "$scratch/pages" || fail 'same-number foreign issue stopped pagination'
    cp "$scratch/page2.json" "$scratch/right-page.json"
    printf '{"data":{"node":{"items":{"pageInfo":{"hasNextPage":false},"nodes":[]}}}}\n' >"$scratch/page2.json"
    run_project none
    cp "$scratch/right-page.json" "$scratch/page2.json"
    echo 'PASS: project identity is repository-qualified across pages and missing targets skip'

    # Match the first closing reference in multiline prose, case-insensitively,
    # with or without a colon, without relying on GNU-only grep -P.
    BRANCH_PR=fix/ordinary-branch
    for closing in 'cLoSeS:' 'fIxEs' 'rEsOlVeS:'; do
        PR_BODY=$(printf 'Summary without an issue reference.\n%s\t #42\nCloses #99\n' "$closing")
        run_project verifying
    done
    PR_BODY='No closing reference here'
    run_project none
    PR_BODY='Closes #99'
    BRANCH_PR=claude/issue-42
    run_project verifying
    PR_BODY=''
    echo 'PASS: branch and mixed-case multiline body extraction work with BSD grep'

    EVENT_NAME=workflow_run
    live_pr current OPEN REVIEW_REQUIRED
    run_project review
    # Branches outside the issue-N convention must use the live PR body.
    BRANCH_WF=fix/ordinary-branch
    run_project review
    live_pr newer OPEN REVIEW_REQUIRED
    run_project none
    live_pr current MERGED APPROVED
    run_project none
    live_pr current CLOSED REVIEW_REQUIRED
    run_project none
    printf '[]\n' >"$scratch/prs.json"
    run_project none
    live_pr current OPEN APPROVED
    run_project ready
    jq '.[0].isCrossRepository = true' "$scratch/prs.json" >"$scratch/fork.json"
    mv "$scratch/fork.json" "$scratch/prs.json"
    run_project none
    live_pr current OPEN REVIEW_REQUIRED
    jq '. + .' "$scratch/prs.json" >"$scratch/ambiguous.json"
    mv "$scratch/ambiguous.json" "$scratch/prs.json"
    run_project none
    live_pr current OPEN REVIEW_REQUIRED
    jq '.workflow_runs[0].conclusion = "failure"' "$scratch/runs.json" >"$scratch/failed.json"
    mv "$scratch/failed.json" "$scratch/runs.json"
    run_project verifying
    echo 'PASS: stale, merged, closed, absent, fork and ambiguous PR completions cannot move cards'
    echo 'PASS: successful current CI preserves approval and reads the live PR issue reference'

    EVENT_NAME=pull_request ACTION=closed MERGED=true
    run_project done
    EVENT_NAME=pull_request_review REVIEW_FIXTURE=REVIEW_REQUIRED
    export REVIEW_FIXTURE
    run_project none
    REVIEW_FIXTURE=APPROVED
    run_project ready
    echo 'PASS: merge and authorized-review event behavior retained'

    # Batches: lane PRs land in batch/**, and one batch PR carries their commits
    # into the default branch. Its name comes from the event, so the fixture
    # uses one that no script would hard-code.
    for wiring in 'BASE_PR: ${{ github.event.pull_request.base.ref }}' \
        'DEFAULT_BRANCH: ${{ github.event.repository.default_branch }}'; do
        grep -Fq "$wiring" .github/workflows/project-automation.yml || fail "missing event input: $wiring"
    done
    cat >"$scratch/page2.json" <<'JSON'
{"data":{"node":{"items":{"pageInfo":{"hasNextPage":false,"endCursor":null},"nodes":[{"id":"RIGHT","content":{"number":42,"repository":{"nameWithOwner":"owner/current"}}},{"id":"ITEM43","content":{"number":43,"repository":{"nameWithOwner":"owner/current"}}},{"id":"ITEM45","content":{"number":45,"repository":{"nameWithOwner":"owner/current"}}},{"id":"ITEM46","content":{"number":46,"repository":{"nameWithOwner":"owner/current"}}},{"id":"ITEM47","content":{"number":47,"repository":{"nameWithOwner":"owner/current"}}}]}}}}
JSON
    # Issue 44 is not on the board, 45 is only named for another repository, and
    # 43 is named twice.
    cat >"$scratch/commits1.json" <<'JSON'
[{"commit":{"message":"feat: first lane (#12)\n\nCloses #43"}},{"commit":{"message":"fix: second lane\n\nfixes: #44\nCloses owner/other#45"}}]
JSON
    cat >"$scratch/commits2.json" <<'JSON'
[{"commit":{"message":"fix: third lane\n\nCloses #46\nRESOLVES #47"}},{"commit":{"message":"docs: no reference"}},{"commit":{"message":"fix: fourth lane\n\nCloses #42\n\nCloses #43"}}]
JSON
    export BASE_PR=trunk DEFAULT_BRANCH=trunk COMMITS_FIXTURE=readable
    EVENT_NAME=pull_request ACTION=closed MERGED=true

    for BASE_PR in batch/m12 release/1.x; do
        run_project none
        grep -qx "PR merged into $BASE_PR, not the default branch trunk, skipping" "$scratch/log" ||
            fail 'merge outside the default branch not explained'
        [ "$(grep -c '' "$scratch/log")" = 1 ] || fail 'merge outside the default branch logs more than one line'
    done
    echo 'PASS: a merge into any branch but the default one writes nothing'

    # An ordinary PR still moves its one issue, whatever its commits name.
    BASE_PR=trunk
    run_project done
    BRANCH_PR=fix/ordinary-branch PR_BODY=$(printf 'Closes #42\nCloses #43\n')
    run_project done
    echo 'PASS: an ordinary merge into the default branch moves its one issue'

    BRANCH_PR=batch/m12 PR_BODY='| Issue | Title |'
    : >"$scratch/mutations"
    bash "$scratch/project.sh" >"$scratch/log" 2>&1 || fail 'project step failed for a batch merge'
    [ "$(grep '^i=' "$scratch/mutations" | sort)" = "$(printf 'i=%s\n' ITEM43 ITEM46 ITEM47 RIGHT)" ] ||
        fail 'batch merge did not move exactly the issues its commits close'
    [ "$(grep -cx 'v=done' "$scratch/mutations")" = 4 ] || fail 'batch merge wrote a status other than Done'
    grep -qx 'Issue #44 not in project, skipping' "$scratch/log" || fail 'missing batch issue not reported'
    : >"$scratch/mutations"
    if WRITE_FAILS=ITEM43 bash "$scratch/project.sh" >"$scratch/log" 2>&1; then
        fail 'a failed board write did not fail the step'
    fi
    [ "$(grep '^i=' "$scratch/mutations" | sort)" = "$(printf 'i=%s\n' ITEM46 ITEM47 RIGHT)" ] ||
        fail 'a failed board write stopped the other issues of the batch'
    grep -qx '::error::Could not set to Done: #43' "$scratch/log" || fail 'failed board write not reported'
    COMMITS_FIXTURE=unreadable
    run_project none
    grep -q 'Could not read the commits of batch PR #7' "$scratch/log" || fail 'unreadable batch commits not reported'
    echo 'PASS: a batch merge moves every issue its commits close, or none when they cannot be read'

    EVENT_NAME=workflow_run BRANCH_WF=batch/m12
    live_pr current OPEN REVIEW_REQUIRED
    ci_runs() {
        jq -n --arg push "$1" --arg pr "$2" '{workflow_runs: [
            {event:"push",conclusion:$push}, {event:"pull_request",conclusion:$pr}
            | select(.conclusion != "") | . + {name:"Build & Validate",status:"completed"}]}' >"$scratch/runs.json"
    }
    ci_runs success ''
    run_project none
    ci_runs success success
    run_project review
    ci_runs failure success
    run_project review
    ci_runs success failure
    run_project verifying
    echo 'PASS: push runs never count as the CI of a pull request'
else
    echo 'SKIP: organization project workflow not enabled'
fi

if [ -f .github/workflows/deploy-preview.yml ]; then
    extract_step .github/workflows/deploy-preview.yml 'Derive preview alias from PR number' "$scratch/alias.sh"
    export GITHUB_OUTPUT="$scratch/output" MAX_ALIAS_LENGTH=40
    preview_alias() {
        : >"$GITHUB_OUTPUT"
        PR_NUMBER="$1" HEAD_REF="$2" bash "$scratch/alias.sh" || fail 'alias step failed'
        cat "$GITHUB_OUTPUT"
    }
    first=$(preview_alias 101 feature/foo)
    second=$(preview_alias 102 feature-foo)
    [ "$first" = alias=pr-101 ] && [ "$second" = alias=pr-102 ] || fail 'colliding branches share an alias'
    [ "$(preview_alias 101 renamed/branch)" = "$first" ] || fail 'PR alias changed with branch name'
    [ "$(preview_alias 103 "$(printf '%080d' 0)")" = alias=pr-103 ] || fail 'long branch changed alias'
    if PR_NUMBER='1;false' bash "$scratch/alias.sh" >/dev/null 2>&1; then fail 'invalid PR number accepted'; fi
    if PR_NUMBER=123 MAX_ALIAS_LENGTH=5 bash "$scratch/alias.sh" >/dev/null 2>&1; then fail 'overlong DNS alias accepted'; fi
    echo 'PASS: preview aliases are PR-unique, stable and DNS-budget checked'
else
    echo 'SKIP: Cloudflare preview workflow not enabled'
fi
