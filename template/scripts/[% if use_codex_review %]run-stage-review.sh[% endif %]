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
user_focus=false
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
        --focus)
            [[ "$2" != -* ]] || die "focus must not start with a flag"
            user_focus=true
            ;;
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
        [ -z "$1" ] || user_focus=true
        args+=("$1")
        shift
        ;;
    esac
done

[ -z "$metadata" ] || "$envelope" || die "$metadata requires --envelope"
# shellcheck source=/dev/null
. "$assets/lib/review-scope.sh"
# The policy reader, dispatchers and diff helpers must see the same history.
export GIT_NO_REPLACE_OBJECTS=1
g() { git -C "$repo" "$@"; }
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
dispatch_rev="$(g merge-base "$base_sha" "$anchor")" || die "cannot resolve the review base"
rev="$dispatch_rev"
if [ "$scope" = commit ]; then
    # The first parent excludes the reviewed commit even after merge. Its
    # merge base excludes earlier policy edits on the same feature branch.
    parent="$(resolve_commit "$anchor^1")" || die "no governing parent for commit $anchor"
    rev="$(g merge-base "$base_sha" "$parent")" || die "cannot resolve the governing revision"
    export STAGE_REVIEW_COMMIT_REV="$rev"
    # stage-review independently reads the registry at the commit's merge
    # base even with --policy. Refuse a different binding before dispatch.
    g diff --quiet --no-ext-diff --no-textconv "$rev" "$dispatch_rev" -- agent-registry.json ||
        die "commit review would dispatch with a different agent-registry.json than the governing revision"
fi
# The runner receives a SHA, so only this layer knows the upstream name.
if [ -n "$base" ]; then
    (cd "$repo" && warn_if_base_stale "$base")
fi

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
if [ -n "$policy" ]; then
    # Preserve the exact bytes the envelope runner compares to run policy.
    [ -f "$policy" ] || die "missing policy $policy"
    cat <"$policy" >"$scratch/policy.json" || die "cannot snapshot policy $policy"
else
    # Use the pinned reader with per-finder resolution, including in the
    # template repo whose older scripts/ reader lacks finder_models.
    mkdir "$scratch/lib"
    read_base .devflow.toml "$scratch/.devflow.toml"
    read_base "$assets/devflow-policy.mjs" "$scratch/devflow-policy.mjs"
    read_base "$assets/lib/toml-lite.mjs" "$scratch/lib/toml-lite.mjs"
    # Exit 3 includes a complete projection without a Taskfile target list.
    node "$scratch/devflow-policy.mjs" resolve --policy "$scratch/.devflow.toml" \
        --registry "$registry" --json >"$scratch/policy.json" || [ "$?" = 3 ] || die "policy resolution failed"
fi
policy="$scratch/policy.json"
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

# Preflight the whole list before dispatching one finder at a time.
"$envelope" && [ "$count" -gt 1 ] && die "--envelope requires one finder"
# shellcheck source=/dev/null
. "$assets/lib/finder-policy.sh"
agents=()
prompt_finders=()
no_prompt=false
for slug in "${selected[@]}"; do
    kind="$(jq -er --arg f "$slug" '.finders[] | select(.slug == $f) | .kind // "cli"' "$registry")" ||
        die "unregistered finder '$slug'"
    case "$kind" in
    agent)
        [ -z "$reasoning" ] || die "--reasoning cannot be used with agent finder '$slug' because policy sets its effort"
        agents+=("$slug")
        prompt_finders+=("$slug")
        ;;
    cli)
        target="$(jq -er --arg f "$slug" '.finders[] | select(.slug == $f) | .invocation.target' "$registry")" ||
            die "missing CLI target for $slug"
        tool="${target#"$stage:"}"
        finder_binding_check "$registry" "$slug" "$stage" "$tool"
        [ "$tool" = codex ] || [ "$repo" = . ] || die "--repo-root requires Codex"
        if [ "$tool" != codex ]; then
            prompt_finders+=("$slug")
            [ "$tool" != coderabbit ] || no_prompt=true
        fi
        ;;
    *) die "'$slug' is not a local finder" ;;
    esac
done
# The pinned finder reader does not project review_guidelines. Parse the
# governing table with its own TOML parser, even for a caller's projection.
# Only non-Codex prompts need this addition. Codex assembles its own.
review_context=
if [ "${#prompt_finders[@]}" -gt 0 ]; then
    if [ ! -f "$scratch/.devflow.toml" ]; then
        mkdir "$scratch/lib"
        read_base .devflow.toml "$scratch/.devflow.toml"
        read_base "$assets/lib/toml-lite.mjs" "$scratch/lib/toml-lite.mjs"
    fi
    (cd "$scratch" && node --input-type=module <<'JS'
import { readFileSync, writeFileSync } from "node:fs"
import { parseToml } from "./lib/toml-lite.mjs"
const table = parseToml(readFileSync(".devflow.toml", "utf8")).review_guidelines ?? {}
if (typeof table !== "object" || Array.isArray(table) || ("file" in table && "text" in table))
  throw Error("invalid review_guidelines table")
for (const key of ["file", "text", "challenge_focus", "review_focus"]) {
  if (!(key in table)) continue
  const value = table[key]
  if (typeof value !== "string" || value.includes("\0")) throw Error("invalid review_guidelines." + key)
  if (key === "file" && (!value || /^[-/]|[\\\r\n]/.test(value) || value.split("/").includes("..")))
    throw Error("review_guidelines.file must be a repository-relative path")
  writeFileSync(key, value)
}
JS
    ) || die "cannot read governing review guidelines"
    if [ -f "$scratch/file" ]; then
        read_base "$(cat "$scratch/file")" "$scratch/text"
    elif [ ! -f "$scratch/text" ]; then
        entry="$(g ls-tree "$rev" -- docs/review-guidelines.md)"
        [ -z "$entry" ] || read_base docs/review-guidelines.md "$scratch/text"
    fi
    if [ -f "$scratch/text" ]; then
        review_context="Repository review guidelines at $rev:
$(cat "$scratch/text")"
    fi
    if ! "$user_focus" && [ -s "$scratch/${stage}_focus" ]; then
        review_context="${review_context:+$review_context$'\n\n'}Configured $stage focus: $(cat "$scratch/${stage}_focus")"
    fi
    if "$user_focus" && [ -n "$review_context" ]; then
        review_context="$review_context"$'\n\nCaller focus:'
    fi
    if "$no_prompt" && [ -n "$review_context" ]; then
        die "the CodeRabbit CLI cannot accept the repository review instructions"
    fi
fi

# The pinned dispatcher forwards --focus as one argument to the prompt.
# Prefix repository text so it cannot be parsed as a runner option.
finder_args() {
    local name
    pass=("${args[@]}")
    for name in ${prompt_finders[@]+"${prompt_finders[@]}"}; do
        if [ "$name" = "$1" ] && [ -n "$review_context" ]; then
            pass=("$stage" --focus "$review_context" "${args[@]:1}")
        fi
    done
}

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

# Use the same separate staged, unstaged and untracked inputs as the prompt.
# A combined diff against HEAD cannot see an intermediate staged version.
worktree_snapshot() (
    cd "$repo"
    review_status="$(git_status_porcelain)" || die "cannot read review status"
    : >"$scratch/raw"
    : >"$scratch/nested"
    collect_worktree_diff "$scratch"
    git hash-object "$scratch/raw" "$scratch/nested"
)
snapshot=
if [ "$count" -gt 1 ] && [ "${#agents[@]}" = 0 ] && { [ "$scope" = auto ] || [ "$scope" = uncommitted ]; }; then
    snapshot="$(worktree_snapshot)"
fi

# Every dispatch must start and finish on the captured revision. Explicit
# refs are pinned above. Implicit scopes must keep their live default base
# because adding --base would change what the runner reviews.
check_subject() {
    local current dirty
    [ "$(resolve_commit HEAD)" = "$head_sha" ] || die "review HEAD changed during dispatch"
    if [ -z "$base" ]; then
        current="$(cd "$repo" && review_default_base)"
        [ -n "$current" ] && [ "$(resolve_commit "$current")" = "$base_sha" ] || die "default review base changed during dispatch"
    fi
    if [ "${#agents[@]}" -gt 0 ]; then
        dirty="$(cd "$repo" && git_status_porcelain)" || die "cannot check review checkout"
        [ -z "$dirty" ] || die "agent reviews require a clean checkout at $head_sha"
    elif [ -n "$snapshot" ]; then
        [ "$(worktree_snapshot)" = "$snapshot" ] || die "review worktree or index changed during dispatch"
    fi
}

# Keep the runner status even when later finders must still run.
dispatch() {
    check_subject
    status=0
    "$@" || status=$?
    check_subject
}

if "$envelope" || { [ "$count" = 1 ] && [ "${#agents[@]}" = 0 ]; }; then
    [ -z "$base" ] || args+=(--base "$base_sha")
    [ -z "$finder" ] || args+=(--finder "$finder")
    finder_args "${selected[0]}"
    dispatch "$dispatcher" "${pass[@]}" --policy "$policy"
    exit "$status"
fi

if [ "${#agents[@]}" -gt 0 ]; then
    [ "$repo" = . ] || die "agent finders require a local branch review"
    args+=(--base "$rev")
elif [ -n "$base" ]; then
    args+=(--base "$base_sha")
fi
for slug in ${agents[@]+"${agents[@]}"}; do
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
    candidate="$("$dispatcher" "${pass[@]}" --finder "$1" --policy "$record/policy.json" \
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

first_failure=0
index=0
for slug in "${selected[@]}"; do
    index=$((index + 1))
    echo "==> [$index/$count] $stage finder $slug" >&2
    finder_args "$slug"
    if [ -d "$scratch/agent-$slug" ]; then
        dispatch run_agent "$slug"
    else
        dispatch "$dispatcher" "${pass[@]}" --finder "$slug" --policy "$policy"
    fi
    [ "$first_failure" != 0 ] || first_failure="$status"
done
exit "$first_failure"
