#!/usr/bin/env bash
# The pinned dispatcher also supports adding a finder. Public tasks only
# select from the resolved stage, so give it a checked projection on selection.
set -euo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_PREFIX
cd "$(dirname "$0")/.."
die() {
    echo "run-stage-review: $*" >&2
    exit 2
}

assets=.claude/skills/dev-flow-support/assets
for file in stage-review.sh finder-review.sh; do
    [ -x "$assets/$file" ] || die "missing executable $assets/$file.
Add universal to categories in .skills-sync.yaml and run task sync:skills.
Commit the assets on the base branch so the review merge base includes them.
For Codex alone, use task challenge:codex or task review:codex."
done
stage="${1:-}"
case "$stage" in
challenge | review) shift ;;
*) die "expected challenge or review" ;;
esac

repo=.
envelope=false
scope=auto
model=
reasoning=
metadata=
base=
commit_ref=
policy=
finder=
args=("$stage")
while [ "$#" -gt 0 ]; do
    case "$1" in
    --finder | --policy | --base | --commit | --repo-root | --focus | --model | --reasoning | --profile | --release | --frozen-render | \
        --run-id | --head | --stage | --round | --slot | --tier | --record-dir | --registry)
        [ -n "${2:-}" ] || die "$1 requires a value"
        case "$1" in
        --finder)
            [ -z "$finder" ] || die "--finder selects one finder"
            finder="$2"
            shift 2
            continue
            ;;
        --policy)
            [ -z "$policy" ] || die "--policy requires exactly one path"
            policy="$2"
            shift 2
            continue
            ;;
        --base)
            [ "$scope" = auto ] || die "choose one review scope"
            scope=base
            base="$2"
            shift 2
            continue
            ;;
        --model) model="$2" ;;
        --reasoning) reasoning="$2" ;;
        --run-id | --head | --stage | --round | --slot | --tier | --record-dir | --registry) metadata="$1" ;;
        --commit)
            [ "$scope" = auto ] || die "choose one review scope"
            scope=commit
            commit_ref="$2"
            shift 2
            continue
            ;;
        --repo-root) repo="$2" ;;
        --focus) [[ "$2" != -* ]] || die "focus must not start with a flag" ;;
        esac
        args+=("$1" "$2")
        shift 2
        ;;
    --envelope)
        envelope=true
        args+=("$1"); shift
        ;;
    --uncommitted)
        [ "$scope" = auto ] || die "choose one review scope"
        scope=uncommitted
        args+=("$1"); shift
        ;;
    -*) die "unknown flag $1" ;;
    *)
        args+=("$1")
        shift
        ;;
    esac
done

[ -z "$metadata" ] || "$envelope" || die "$metadata requires --envelope"
# shellcheck source=/dev/null
. "$assets/lib/review-scope.sh"
g() { GIT_NO_REPLACE_OBJECTS=1 git -C "$repo" "$@"; }
resolve_commit() {
    g rev-parse --verify --quiet --end-of-options "$1^{commit}"
}
head_sha="$(resolve_commit HEAD)"
anchor="$head_sha"
if [ "$scope" = commit ]; then
    anchor="$(resolve_commit "$commit_ref")" || die "cannot resolve commit $commit_ref"
    args+=(--commit "$anchor")
fi
base_ref="${base:-$(cd "$repo" && review_default_base)}"
[ -n "$base_ref" ] || die "no default review base. For worktree-only Codex review use task $stage:codex -- --uncommitted"
base_sha="$(resolve_commit "$base_ref")" || die "cannot resolve the review base. For worktree-only Codex review use task $stage:codex -- --uncommitted"
rev="$(g merge-base "$base_sha" "$anchor")" || die "cannot resolve the review base"
# The runner receives a SHA, so only this layer knows the upstream name.
if [ -n "$base" ]; then
    (cd "$repo" && warn_if_base_stale "$base")
fi

# Auto scope includes uncommitted work. Adding --base would drop it, and
# commit/worktree scopes cannot take --base. Check the implicit ref around
# dispatch instead, including when the stage has only one finder.
check_revision() {
    [ "$(resolve_commit HEAD)" = "$head_sha" ] || die "review HEAD changed during dispatch"
    if [ -z "$base" ]; then
        local current
        current="$(cd "$repo" && review_default_base)"
        [ -n "$current" ] && [ "$(resolve_commit "$current")" = "$base_sha" ] || die "default review base changed during dispatch"
    fi
}
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
read_base() {
    case "$(g --literal-pathspecs ls-tree "$rev" -- "$1")" in
    '100644 blob '* | '100755 blob '*) ;;
    *) die "missing or non-regular $1 at $rev" ;;
    esac
    g show "$rev:$1" >"$2" || die "cannot read $1 at $rev"
}
registry="$scratch/agent-registry.json"
read_base agent-registry.json "$registry"
if [ -z "$policy" ]; then
    # Use the pinned reader with per-finder resolution, including in the
    # template repo whose older scripts/ reader lacks finder_models.
    mkdir "$scratch/lib"
    read_base .devflow.toml "$scratch/.devflow.toml"
    read_base "$assets/devflow-policy.mjs" "$scratch/devflow-policy.mjs"
    read_base "$assets/lib/toml-lite.mjs" "$scratch/lib/toml-lite.mjs"
    policy="$scratch/policy.json"
    # Exit 3 includes a complete projection without a Taskfile target list.
    node "$scratch/devflow-policy.mjs" resolve --policy "$scratch/.devflow.toml" \
        --registry "$registry" --json >"$policy" || [ "$?" = 3 ] || die "policy resolution failed"
fi
[ -f "$policy" ] || die "missing policy $policy"
jq -es --arg stage "$stage" --arg finder "$finder" '
    length == 1 and (.[0] | .policy_schema_version != 3 and
    (.cross_validation.errors // []) == [] and
    (.stages[$stage].finders | type == "array" and length > 0 and
        all(.[]; test("^[a-z0-9]+(-[a-z0-9]+)*$")) and
        ($finder == "" or index($finder) != null)))
' "$policy" >/dev/null || die "invalid policy or finder '$finder' not listed for $stage"
selected=()
while IFS= read -r slug; do
    selected+=("$slug")
done < <(jq -r --arg stage "$stage" '.stages[$stage].finders[]' "$policy")
[ -z "$finder" ] || selected=("$finder")
count="${#selected[@]}"
[ "$count" -gt 0 ] || die "no $stage finders"
[ -z "$model" ] || [ "$count" = 1 ] || die "--model requires one finder"

# Leave ordinary CLI lists and caller-owned envelopes intact. Only automatic
# agent passes need separate records (one immutable slot per envelope).
agents=()
for slug in "${selected[@]}"; do
    kind="$(jq -er --arg f "$slug" '.finders[] | select(.slug == $f) | .kind // "cli"' "$registry")" ||
        die "unregistered finder '$slug'"
    case "$kind" in
    agent)
        [ -z "$reasoning" ] || die "--reasoning cannot be used with agent finder '$slug' because policy sets its effort"
        agents+=("$slug")
        ;;
    cli) ;;
    *) die "'$slug' is not a local finder" ;;
    esac
done
# The public Codex script otherwise accepts only its built-in slug. The
# dispatcher checks aliases, but does not pass --finder-registry to Codex.
export STAGE_REVIEW_REGISTRY="$registry"
dispatcher="$assets/stage-review.sh"
if [ "${#agents[@]}" -gt 0 ]; then
    [ "$scope" = auto ] || [ "$scope" = base ] || die "agent finders require a branch review"
    # The pinned scope helper protects the legacy launchers. This entry
    # point also governs both automatic and caller-owned agent envelopes.
    if ! g diff --quiet --no-ext-diff "$rev" "$head_sha" -- scripts/run-stage-review.sh ||
        ! g diff --quiet --no-ext-diff "$head_sha" -- scripts/run-stage-review.sh; then
        echo "unavailable: an agent cannot review a change to scripts/run-stage-review.sh" >&2
        exit 1
    fi
fi
if "$envelope" || [ "${#agents[@]}" = 0 ]; then
    [ -z "$base" ] || args+=(--base "$base_sha")
    [ -z "$finder" ] || args+=(--finder "$finder")
    check_revision
    status=0
    "$dispatcher" "${args[@]}" --policy "$policy" || status=$?
    check_revision
    exit "$status"
fi

[ "$repo" = . ] || die "agent finders require a local branch review"
args+=(--base "$rev")
for slug in "${agents[@]}"; do
    record="$scratch/agent-$slug"
    mkdir "$record"
    cp "$policy" "$record/policy.json"
    jq -n --arg id "manual-$$-$slug" '{run_id:$id, initiated_by:"human"}' >"$record/run.json"
    jq -er --arg s "$stage" --arg f "$slug" '
        .finder_models[$s][] | select(.finder == $f) | .tier | strings | select(length > 0)
    ' "$policy" >"$record/tier" || die "no resolved tier for $slug"
done

run_agent() {
    local record="$scratch/agent-$1" candidate
    candidate="$("$dispatcher" "${args[@]}" --finder "$1" --policy "$record/policy.json" \
        --envelope --run-id "manual-$$-$1" --head "$head_sha" --stage "$stage" --round 1 \
        --slot "$1" --tier "$(cat "$record/tier")" --record-dir "$record" --registry "$registry")" || return $?
    # The runner prints a candidate path. Surface its contents before cleanup.
    case "$candidate" in
    "$record/candidates/"*.json) cat "$candidate" ;;
    *)
        echo "missing agent candidate for $1" >&2; return 1
        ;;
    esac
}

check_subject() {
    local dirty
    dirty="$(g status --porcelain)"
    [ "$(g rev-parse HEAD)" = "$head_sha" ] && [ -z "$dirty" ] ||
        die "agent reviews require a clean checkout at $head_sha"
}

first_failure=0
index=0
for slug in "${selected[@]}"; do
    index=$((index + 1))
    check_subject
    echo "==> [$index/$count] $stage finder $slug" >&2
    status=0
    if [ -d "$scratch/agent-$slug" ]; then
        run_agent "$slug" || status=$?
    else
        "$dispatcher" "${args[@]}" --finder "$slug" --policy "$policy" || status=$?
    fi
    check_subject
    [ "$first_failure" != 0 ] || first_failure="$status"
done
exit "$first_failure"
