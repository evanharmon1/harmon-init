#!/usr/bin/env bash
# review-scope.sh — resolve WHAT a local-CLI finder reviews.
#
# Sourced, never executed. `resolve_review_scope "$@"` consumes a finder
# runner's remaining arguments and sets three globals:
#
#   scope     — the prose sentence naming the target, for the instructions
#   manifest  — the authoritative git-generated changed-file manifest
#   focus     — any free-text focus the invoker appended
#
# `embed_review_diff` then collects the content diff of that same scope for the
# prompt, bounded and with every gap named (see "Embedded diff" below).
#
# Scope selection and standardize filtering shared by the root and template
# review runners.
#
# The caller must already have cd'd to the repository root.

# Reading a scope must not refresh an index, here or inside a submodule.
export GIT_OPTIONAL_LOCKS=0

review_profile=default
standardize_release=""
standardize_frozen_render=""
standardize_excluded_paths=()
standardize_exclude_pathspecs=()
standardize_fallback=false

# Cap the manifest at 200 entries WITHOUT `head`: head exits early, the git
# producer takes SIGPIPE, and under `set -o pipefail` a >200-entry tree would
# abort the review before Codex ever runs. awk reads to EOF (no SIGPIPE) and
# marks the truncation. Standardize refuses that marker while exclusions are
# active, because its filtered scope cannot be reconstructed by re-enumerating
# the unfiltered Git diff. When exclusions empty the scope, they are cleared
# and the full diff can use the ordinary marker: Git re-enumeration then
# recovers exactly the scope being reviewed.
cap_manifest() {
    awk 'NR <= 200 { print } NR == 201 { print "... (manifest truncated at 200 entries; re-enumerate with git for the full set)" }'
}

# Every manifest and dirty-check goes through these, so no call site can forget
# the flags. Both spell out git's own defaults and therefore change nothing on
# a default config; they exist to neutralize repo/user settings that would
# otherwise hide real changes and make a non-empty target look empty —
# `status.showUntrackedFiles=no` (a tree whose only work is untracked reads
# clean) and `diff.ignoreSubmodules=all` / `submodule.<name>.ignore=all` (a
# commit that only bumps a submodule gitlink reads as no change at all).
git_status_porcelain() {
    git status --porcelain --untracked-files=all --ignore-submodules=none "$@"
}
git_diff_name_status() {
    # `--no-ext-diff` on every diff this file takes: `diff.external` is
    # ordinary repo or user config, and a helper that exits 0 with no output
    # silently empties the manifest and the content diff alike, which reads as
    # "nothing changed" rather than as a failure.
    if [ "${standardize_exclude_pathspecs[0]+set}" = set ]; then
        git diff --no-ext-diff --name-status --ignore-submodules=none "$@" -- \
            "${standardize_exclude_pathspecs[@]}"
    else
        git diff --no-ext-diff --name-status --ignore-submodules=none "$@" --
    fi
}

# The content diff the prompt embeds, with the options that configuration could
# otherwise change fixed. Quoted paths and a leading space on
# blank context lines are load-bearing: with them, no line of file content can
# start in the first column the way a git header does, which is what lets
# bound_review_diff split the diff by file. autoRefreshIndex is off because
# with it on, a diff of the worktree rewrites a stale index.
git_diff_fixed() {
    GIT_DIFF_OPTS='' git -c core.quotePath=true -c diff.suppressBlankEmpty=false \
        -c diff.autoRefreshIndex=false -c diff.relative=false \
        diff --patch --no-ext-diff --no-textconv --no-color \
        --ignore-submodules=none --submodule=short \
        --find-renames=50% -l1000 --unified=3 --inter-hunk-context=0 \
        --diff-algorithm=myers --indent-heuristic --full-index \
        --src-prefix=a/ --dst-prefix=b/ -O/dev/null "$@"
}

git_diff_review_scope() {
    if [ "${standardize_exclude_pathspecs[0]+set}" = set ]; then
        git_diff_fixed "$@" -- "${standardize_exclude_pathspecs[@]}"
    else
        git_diff_fixed "$@" --
    fi
}

# An empty scope has no correct outcome, so no target path may reach Codex
# with one. The model either invents a scope (reviewing whatever it can see)
# or declines — and a decline is textually indistinguishable from a clean
# pass, which is exactly what the local loop's exit condition reads. Refuse
# before spending the model call, and exit NON-ZERO: a capped challenge/review
# loop reads exit status, so a zero here would be banked as the clean pass the
# stage exits on.
refuse_empty_scope() {
    # $1 — the condition, $2 — how to fix it
    echo "Nothing to review: $1" >&2
    echo "$2" >&2
    exit 1
}

# --base reviews committed history only, so uncommitted work is silently out
# of scope. Say so — the surprise compounds when the working tree holds
# exactly the change the operator meant to review. Not applied to --commit:
# naming a specific sha already says the target is not "my current work".
warn_if_dirty() {
    [ -n "$(git_status_porcelain)" ] || return 0
    echo "Note: the working tree is dirty, and --base reviews committed history only." >&2
    echo "      Uncommitted changes are NOT in scope; drop the flag to review the" >&2
    echo "      commits and the working tree together, or pass --uncommitted for" >&2
    echo "      the working tree alone." >&2
}

# An explicit --base gets the same guarantee the auto-detect path already has:
# the comparison base must be the branch the PR will actually merge into. A
# local branch lagging its upstream is precisely the case that path resolves
# refs/remotes/origin/HEAD to avoid — with a stale base, commits that already
# merged upstream sit inside base...HEAD and get reviewed as if this branch
# introduced them. Observed cost: findings against a file the branch never
# touched, and a whole review round spent triaging them.
#
# Advisory, never fatal (exit stays 0): reviewing against a deliberately older
# base is a legitimate thing to ask for, and the run is advisory anyway.
#
# The trigger compares the two MERGE BASES, not "is the upstream tip an
# ancestor of HEAD". Contamination is a property of where each diff starts:
# base...HEAD begins at merge-base(base, HEAD), upstream...HEAD begins at
# merge-base(upstream, HEAD), and the commits the stale base drags in are
# exactly those the second reaches and the first does not. Counting them IS the
# test — a count of zero covers both innocent shapes without a special case:
# a branch carrying nothing of the upstream (the merge bases coincide, so
# base...HEAD is already correct and a warning would be crying wolf), and a
# base that has diverged ahead of its upstream rather than fallen behind.
#
# Testing the upstream tip instead would miss the ordinary half-updated branch
# — base at A, upstream since advanced A→B→C, HEAD carrying B but not yet C —
# where C is not an ancestor of HEAD and yet B's already-merged changes sit
# inside base...HEAD.
#
# Only a local branch has an upstream, and only its SHORT name answers to
# @{upstream} — `refs/heads/main@{upstream}` is not an upstream query and just
# fails, so the full-ref spelling that --base otherwise accepts would skip this
# check silently. Normalize through symbolic-full-name, which maps every local
# spelling (main, heads/main, refs/heads/main) onto one name and resolves tags,
# raw shas, and remote-qualified refs like origin/main to something outside
# refs/heads/ — none of which has an upstream to compare against, and
# origin/main is already the ref this warning would have recommended.
warn_if_base_stale() {
    local full ref upstream mb_base mb_up t_base t_up carried plural
    full="$(git rev-parse --symbolic-full-name "$1" 2>/dev/null || true)"
    case "$full" in
    refs/heads/*) ref="${full#refs/heads/}" ;;
    *) return 0 ;;
    esac
    upstream="$(git rev-parse --abbrev-ref "${ref}@{upstream}" 2>/dev/null || true)"
    [ -n "$upstream" ] || return 0
    mb_base="$(git merge-base "$ref" HEAD 2>/dev/null || true)"
    mb_up="$(git merge-base "$upstream" HEAD 2>/dev/null || true)"
    { [ -n "$mb_base" ] && [ -n "$mb_up" ]; } || return 0
    carried="$(git rev-list --count "${mb_base}..${mb_up}" 2>/dev/null || echo 0)"
    [ "$carried" -gt 0 ] || return 0
    # Commits are the unit of the count but trees are the unit of the review:
    # an upstream gap that nets out to nothing — a change and its revert — puts
    # commits between the two merge bases while leaving base...HEAD and
    # upstream...HEAD byte-identical. Codex would read the same diff either way,
    # so warning there is the same crying-wolf this check exists to avoid.
    t_base="$(git rev-parse "${mb_base}^{tree}" 2>/dev/null || true)"
    t_up="$(git rev-parse "${mb_up}^{tree}" 2>/dev/null || true)"
    [ "$t_base" != "$t_up" ] || return 0
    if [ "$carried" -eq 1 ]; then
        plural=""
    else
        plural="s"
    fi
    echo "Warning: base '$1' lags its upstream '${upstream}', so the review scope $1...HEAD" >&2
    echo "         contains ${carried} commit${plural} that already merged upstream." >&2
    echo "         Pass --base ${upstream} to review only this branch's changes." >&2
}

# Pin the committed half to two commit ids, once. The manifest and the
# embedded diff both use these, so a ref that moves while the prompt is being
# built cannot make them describe different ranges. Fails without a merge base.
pin_branch_range() {
    review_diff_to="$(git rev-parse --verify --quiet 'HEAD^{commit}')" &&
        review_diff_from="$(git merge-base "$1" "$review_diff_to" 2>/dev/null)"
}

# Set review_commit_parent to the first parent of the pinned commit, or to
# nothing for a root commit. Revision traversal hides parents at a shallow
# boundary, so read the commit header: missing history must not masquerade as a
# genuine root.
resolve_commit_parent() {
    local header
    header="$(git cat-file -p "$review_diff_to")" || {
        echo "could not read the reviewed commit" >&2
        exit 2
    }
    review_commit_parent="$(LC_ALL=C sed -n '/^$/q; s/^parent //p' <<<"$header")"
    review_commit_parent="${review_commit_parent%%$'\n'*}"
    if [ -n "$review_commit_parent" ] && ! git cat-file -e "${review_commit_parent}^{commit}"; then
        echo "parent history unavailable at $review_commit_parent; fetch the missing history before reviewing" >&2
        exit 2
    fi
}

resolve_review_scope() {
    scope=""
    manifest=""
    focus=""
    review_diff_spec=""
    # The committed half's two endpoints, and the complete `git status` list
    # the worktree half was resolved from (the manifest's copy is capped).
    review_diff_from=""
    review_diff_to=""
    review_status=""
    # Which explicit target flag was given, plus the wording its empty-scope
    # refusal should use. Resolved during parsing, acted on after it.
    target_kind=""
    empty_desc=""
    empty_hint=""
    # The --base ref itself, kept because the post-parse warnings need it: it is
    # otherwise only reachable interpolated into the scope sentence.
    base_ref=""
    review_profile=default
    standardize_release=""
    standardize_frozen_render=""
    standardize_excluded_paths=()
    standardize_exclude_pathspecs=()
    standardize_fallback=false
    require_single_target() {
        if [ -n "$scope" ]; then
            echo "conflicting target flags: --base, --uncommitted, and --commit are mutually exclusive." >&2
            exit 2
        fi
    }
    while [ $# -gt 0 ]; do
        case "$1" in
        --profile)
            if [ "$#" -lt 2 ]; then
                echo "--profile requires a value" >&2
                exit 2
            fi
            [ "$review_profile" = default ] || {
                echo "--profile may be specified only once" >&2
                exit 2
            }
            case "$2" in
            standardize) review_profile=standardize ;;
            *)
                echo "unsupported review profile '$2' (supported: standardize)" >&2
                exit 2
                ;;
            esac
            shift 2
            ;;
        --release)
            if [ "$#" -lt 2 ]; then
                echo "--release requires a value" >&2
                exit 2
            fi
            [ -z "$standardize_release" ] || {
                echo "--release may be specified only once" >&2
                exit 2
            }
            standardize_release="$2"
            shift 2
            ;;
        --frozen-render)
            if [ "$#" -lt 2 ]; then
                echo "--frozen-render requires a value" >&2
                exit 2
            fi
            [ -z "$standardize_frozen_render" ] || {
                echo "--frozen-render may be specified only once" >&2
                exit 2
            }
            standardize_frozen_render="$2"
            shift 2
            ;;
        --base)
            if [ $# -lt 2 ]; then
                echo "$1 requires a value" >&2
                exit 2
            fi
            require_single_target
            # Fail fast on a typo/stale/unfetched ref: without this, an expensive
            # Codex run would launch with a nonsense scope and no manifest.
            if ! git rev-parse --verify --quiet "$2^{commit}" >/dev/null; then
                echo "--base '$2' does not resolve to a commit (typo, or fetch the ref first)." >&2
                exit 2
            fi
            if ! pin_branch_range "$2"; then
                echo "--base '$2' shares no merge base with HEAD (unrelated history) — the diff would be meaningless." >&2
                exit 2
            fi
            scope="Review the changes on the current branch relative to base branch '$2' (the merge-base diff $2...HEAD)."
            manifest="$(git_diff_name_status "$review_diff_from" "$review_diff_to" 2>/dev/null | cap_manifest || true)"
            target_kind="base"
            review_diff_spec="base:$2"
            base_ref="$2"
            empty_desc="the merge-base diff $2...HEAD is empty — HEAD changes no files beyond '$2'."
            # --commit belongs here too: a branch whose commits net out to no change
            # (an add and its revert) is already committed and has a clean tree, so
            # both of the other two remedies would be dead ends.
            empty_hint="Drop --base to review the commits and the working tree together, pass --uncommitted for working-tree changes only, or --commit <sha> for a single commit."
            shift 2
            ;;
        --commit)
            if [ $# -lt 2 ]; then
                echo "$1 requires a value" >&2
                exit 2
            fi
            require_single_target
            if ! review_diff_to="$(git rev-parse --verify --quiet "$2^{commit}")"; then
                echo "--commit '$2' does not resolve to a commit." >&2
                exit 2
            fi
            scope="Review the changes introduced by commit $2."
            # First-parent diff for commits with a parent: diff-tree -m would also
            # emit each merge parent's diff, pulling pre-merge mainline files into
            # the "authoritative" manifest. Only a root commit is compared with the
            # empty tree.
            resolve_commit_parent
            review_diff_from="${review_commit_parent:-$(git hash-object -t tree /dev/null)}"
            manifest="$(git_diff_name_status "$review_diff_from" "$review_diff_to" 2>/dev/null | cap_manifest || true)"
            target_kind="commit"
            review_diff_spec="commit:$2"
            empty_desc="commit $2 changes no files (an empty commit, or a merge with no first-parent change)."
            empty_hint="Pass --base <ref> for a branch-scoped review, or name a commit that touches files."
            shift 2
            ;;
        --uncommitted)
            require_single_target
            scope="Review the uncommitted work in this repository: staged, unstaged, and untracked changes."
            review_status="$(git_status_porcelain || true)"
            manifest="$(cap_manifest <<<"$review_status")"
            target_kind="uncommitted"
            review_diff_spec="worktree"
            empty_desc="the working tree is clean — there is no staged, unstaged, or untracked work."
            empty_hint="Pass --base <ref> to review the branch's commits instead."
            shift
            ;;
        *)
            focus="${focus:+${focus} }$1"
            shift
            ;;
        esac
    done

    # Checked after the parse loop, not inside it: an empty diff is a property of
    # a fully-resolved target, so reporting it mid-parse would mask a genuine
    # argument error (e.g. `--base <ref> --uncommitted` must still be rejected as
    # conflicting flags, whatever that base's diff contains).
    if [ "$target_kind" = "base" ]; then
        warn_if_dirty
        warn_if_base_stale "$base_ref"
    fi
    if [ "$review_profile" = standardize ]; then
        [ -n "$standardize_release" ] || {
            echo "--profile standardize requires --release <release>" >&2
            exit 2
        }
        [ -n "$standardize_frozen_render" ] || {
            echo "--profile standardize requires --frozen-render <bundle>" >&2
            exit 2
        }
    elif [ -n "$standardize_release" ] || [ -n "$standardize_frozen_render" ]; then
        echo "--release and --frozen-render require --profile standardize" >&2
        exit 2
    fi
    if [ -n "$target_kind" ] && [ -z "$manifest" ]; then
        refuse_empty_scope "$empty_desc" "$empty_hint"
    fi

    if [ -z "$scope" ]; then
        # BOTH halves are resolved before either is chosen, because a branch
        # carrying commits AND uncommitted work is the ordinary state mid-loop —
        # fixes are not committed until the PR stage — and the two scopes are
        # disjoint: `git status` sees the worktree, `${base}...HEAD` sees the
        # commits. Choosing one used to silently drop the other, so a re-run after
        # an uncommitted fix reviewed that fix alone and reported the clean pass
        # the challenge/review stage exits on: the pass attested to the fix rather
        # than to the change. Resolving both and reviewing both is what keeps the
        # exit condition honest without relying on the operator remembering to
        # commit between rounds.
        #
        # One `git status` call feeds both the choice and the manifest, so a tree
        # cleaned between two calls cannot make the run pick a scope it then fails
        # to enumerate.
        #
        # No `|| true` on either half here, unlike the explicit target flags above:
        # those refuse when their one manifest comes back empty, so a failed git
        # call there still fails closed. This path composes two halves, so a failure
        # swallowed into "" would leave the OTHER half non-empty, satisfy the guard,
        # and ship a partial review that exits 0 — the precise shape of the bug this
        # path exists to close.
        if ! review_status="$(git_status_porcelain)"; then
            echo "git status failed; refusing rather than reading an unreadable worktree as clean." >&2
            exit 2
        fi
        dirty_manifest="$(cap_manifest <<<"$review_status")"

        # origin/HEAD (the remote's actual default branch) outranks local
        # branch-name guesses: a stray local `main` in a develop-default repo must
        # not silently become the comparison base. The remote-qualified ref is
        # kept as-is — stripping origin/ could name a branch that does not exist
        # locally. Name guesses only apply to remoteless repos.
        base="$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || true)"
        if [ -z "$base" ]; then
            for candidate in main master; do
                if git rev-parse --verify --quiet "$candidate" >/dev/null; then
                    base="$candidate"
                    break
                fi
            done
        fi
        # An unresolvable base is fatal, on a dirty tree as much as a clean one.
        # Degrading to the worktree half would be the old bug in a new place: the
        # run would review a fraction of the change and still exit 0, and the
        # stage's exit condition reads the status, not the stderr warning. Which
        # commits are missing is exactly what cannot be determined here, so there
        # is no honest partial scope to fall back to — make the narrowing an
        # explicit act instead. `--uncommitted` is the one-flag way to say "the
        # worktree really is all I want reviewed".
        base_problem=""
        if [ -z "$base" ] || ! git rev-parse --verify --quiet "$base" >/dev/null; then
            base_problem="no base branch could be detected (no origin/HEAD, no local main or master)"
        elif ! pin_branch_range "$base"; then
            base_problem="the auto-detected base '${base}' shares no merge base with HEAD"
        fi
        if [ -n "$base_problem" ]; then
            # Not refuse_empty_scope: nothing was resolved to be empty. This is a
            # repository/argument problem, and it keeps the usage exit code (2)
            # the explicit target flags use for the same class of failure.
            echo "Could not resolve a base to review this branch against: ${base_problem}." >&2
            echo "Refusing rather than reviewing the working tree alone — a partial review that" >&2
            echo "exits 0 reads as the clean pass a challenge/review stage exits on." >&2
            echo "Name a target explicitly: --base <ref>, --uncommitted, or --commit <sha>." >&2
            exit 2
        fi
        # Commits beyond the base do not guarantee a non-empty diff (an empty
        # commit, or one later reverted), and an empty diff is indistinguishable
        # from no commits at all here — both simply leave this half out.
        if ! base_manifest="$(git_diff_name_status "$review_diff_from" "$review_diff_to" | cap_manifest)"; then
            echo "git diff ${base}...HEAD failed; refusing rather than reading an unreadable" >&2
            echo "branch diff as an empty half (a partial clone missing objects, for one)." >&2
            exit 2
        fi

        if [ -n "$base_manifest" ] && [ -n "$dirty_manifest" ]; then
            scope="Review the complete current change, which has two parts: (1) the commits on this branch relative to base branch '${base}' — the merge-base diff ${base}...HEAD — and (2) the uncommitted work in the working tree: staged, unstaged, and untracked changes. BOTH parts are in scope and must be reviewed as one change. The uncommitted part is typically a fix to the committed part, so do not treat either part as settled background for the other; a file may legitimately appear in both."
            # Each half is capped independently: a single 200-entry cap over the
            # concatenation would let a large committed half swallow the worktree
            # half whole, which is the exact silent narrowing this path exists to
            # prevent. The prompt goes over stdin, so the extra entries are cheap.
            manifest="Committed changes (git diff --name-status ${base}...HEAD):
${base_manifest}

Uncommitted changes (git status --porcelain):
${dirty_manifest}"
            review_diff_spec="both:${base}"
            echo "==> Reviewing branch changes against ${base} AND uncommitted work (both halves in scope)"
        elif [ -n "$dirty_manifest" ]; then
            scope="Review the uncommitted work in this repository: staged, unstaged, and untracked changes."
            manifest="$dirty_manifest"
            review_diff_spec="worktree"
            echo "==> Reviewing uncommitted work (HEAD changes no files beyond ${base})"
        elif [ -n "$base_manifest" ]; then
            scope="Review the changes on the current branch relative to base branch '${base}' (the merge-base diff ${base}...HEAD)."
            manifest="$base_manifest"
            review_diff_spec="base:${base}"
            echo "==> Reviewing branch changes against ${base} (clean working tree)"
        elif [ "$(git rev-list --count "${base}..HEAD" 2>/dev/null || echo 0)" -eq 0 ]; then
            refuse_empty_scope \
                "the working tree is clean and HEAD has no commits beyond ${base}." \
                "Pass --base <ref> or --commit <sha> to name a target explicitly."
        else
            refuse_empty_scope \
                "the working tree is clean and the merge-base diff ${base}...HEAD is empty — the commits beyond ${base} change no files." \
                "Pass --commit <sha> to review a specific commit."
        fi
    fi

    # Backstop for every path, so the invariant does not depend on each one
    # remembering it. The explicit target flags build their manifest through
    # `|| true`, so a git call that failed rather than returning nothing arrives
    # here as an empty one — and a new target path added later inherits the guard
    # for free instead of having to re-derive it.
    if [ -z "$manifest" ]; then
        refuse_empty_scope \
            "the resolved target contains no changed files." \
            "Name a target explicitly with --base <ref>, --commit <sha>, or --uncommitted."
    fi
}

# Apply the standardize profile after resolving the committed review scope. The frozen-render helper is intentionally a read-only
# consumer of a pre-generated bundle: it never invokes Copier or fetches a
# template. Its NUL-delimited result is kept as pathspecs so unusual filenames
# remain literal and the manifest and content diff use the same exclusions.
review_scope_apply_profile() {
    [ "$review_profile" = standardize ] || return 0
    [ "$target_kind" = base ] || {
        echo "--profile standardize requires a branch-scoped --base review" >&2
        exit 2
    }
    local base_oid head_oid range repo_root helper_candidate helper_entry helper_tree_path
    local helper_metadata helper_mode helper_type helper_object_oid helper_blob helper_file helper_probe
    local helper_probe_status exclusions_file path filtered_manifest helper_dir
    local verifier_path verifier_entry verifier_metadata verifier_tree_path verifier_mode
    local verifier_type verifier_object_oid
    case "$review_diff_spec" in
    base:*)
        base_oid="$review_diff_from"
        head_oid="$review_diff_to"
        ;;
    *)
        echo "--profile standardize requires a committed branch diff" >&2
        exit 2
        ;;
    esac

    repo_root="$(git rev-parse --show-toplevel)" || {
        echo "could not locate the review repository root" >&2
        exit 2
    }
    # The merge-base copy fixes exclusion policy outside the reviewed head.
    helper_blob=""
    for helper_candidate in \
        .claude/skills/standardize-repo/assets/diff-template.sh \
        .agents/skills/standardize-repo/assets/diff-template.sh \
        ai/skills/repo/standardize-repo/assets/diff-template.sh; do
        if ! helper_entry="$(git ls-tree -r --full-tree "$base_oid" -- ":(literal)$helper_candidate")"; then
            echo "could not inspect the standardize helper at merge base $base_oid" >&2
            exit 2
        fi
        [ -n "$helper_entry" ] || continue
        case "$helper_entry" in
        *$'\t'*) ;;
        *) continue ;;
        esac
        helper_metadata="${helper_entry%%$'\t'*}"
        helper_tree_path="${helper_entry#*$'\t'}"
        [ "$helper_tree_path" = "$helper_candidate" ] || continue
        read -r helper_mode helper_type helper_object_oid <<<"$helper_metadata"
        [ "$helper_type" = blob ] || continue
        case "$helper_mode" in
        100644 | 100755)
            helper_blob="$helper_object_oid"
            break
            ;;
        esac
    done
    [ -n "$helper_blob" ] || {
        echo "standardize profile unavailable at merge base $base_oid: no regular helper supports --review-exclusions; it is unavailable until a supporting helper exists at the merge base" >&2
        exit 2
    }
    # The helper runs from a private directory so that its sibling bundle
    # verifier, when the merge-base package ships one, sits beside it.
    helper_dir="$(mktemp -d "${TMPDIR:-/tmp}/harmon-standardize-helper.XXXXXX")" || {
        echo "could not create a temporary standardize helper directory" >&2
        exit 2
    }
    helper_file="$helper_dir/diff-template.sh"
    if ! git cat-file blob "$helper_blob" >"$helper_file"; then
        rm -rf -- "$helper_dir"
        echo "could not materialize the standardize helper from merge base $base_oid" >&2
        exit 2
    fi
    helper_probe_status=0
    if helper_probe="$(bash "$helper_file" --review-exclusions 2>&1)"; then
        :
    else
        helper_probe_status=$?
    fi
    if [ "$helper_probe_status" -ne 0 ] && [[ "$helper_probe" == *unknown*--review-exclusions* ]]; then
        rm -rf -- "$helper_dir"
        echo "standardize profile unavailable at merge base $base_oid: the helper does not support --review-exclusions; it is unavailable until a supporting helper exists at the merge base" >&2
        exit 2
    fi
    # harmon-devkit v0.66.0+ helpers authenticate the frozen-render bundle with
    # a sibling render-bundle.sh and refuse to compute exclusions without it.
    # Take that verifier from the SAME merge-base package as the helper, never
    # from the reviewed head or the caller's bundle. Only a regular file is
    # materialized: an older package ships none and its helper needs none,
    # and a newer helper fails closed on its own when the verifier is absent.
    verifier_path="${helper_candidate%/*}/render-bundle.sh"
    if ! verifier_entry="$(git ls-tree -r --full-tree "$base_oid" -- ":(literal)$verifier_path")"; then
        rm -rf -- "$helper_dir"
        echo "could not inspect the standardize bundle verifier at merge base $base_oid" >&2
        exit 2
    fi
    if [ -n "$verifier_entry" ]; then
        verifier_metadata="${verifier_entry%%$'\t'*}"
        verifier_tree_path="${verifier_entry#*$'\t'}"
        read -r verifier_mode verifier_type verifier_object_oid <<<"$verifier_metadata"
        case "$verifier_tree_path:$verifier_type:$verifier_mode" in
        "$verifier_path:blob:100644" | "$verifier_path:blob:100755")
            if ! git cat-file blob "$verifier_object_oid" >"$helper_dir/render-bundle.sh"; then
                rm -rf -- "$helper_dir"
                echo "could not materialize the standardize bundle verifier from merge base $base_oid" >&2
                exit 2
            fi
            ;;
        esac
    fi
    exclusions_file="$(mktemp "${TMPDIR:-/tmp}/harmon-standardize-exclusions.XXXXXX")" || {
        rm -rf -- "$helper_dir"
        echo "could not create a temporary exclusions file" >&2
        exit 2
    }
    if ! bash "$helper_file" --review-exclusions --release "$standardize_release" \
        --frozen-render "$standardize_frozen_render" --base "$base_oid" \
        --head "$head_oid" "$repo_root" >"$exclusions_file"; then
        rm -rf -- "$helper_dir" "$exclusions_file"
        echo "could not compute the standardize frozen-render exclusions" >&2
        exit 2
    fi
    standardize_excluded_paths=()
    while IFS= read -r -d '' path; do
        standardize_excluded_paths+=("$path")
    done <"$exclusions_file"
    rm -rf -- "$helper_dir" "$exclusions_file"

    standardize_exclude_pathspecs=()
    if [ "${standardize_excluded_paths[0]+set}" = set ]; then
        for path in "${standardize_excluded_paths[@]}"; do
            standardize_exclude_pathspecs+=(":(top,exclude,literal)$path")
        done
    fi

    if ! filtered_manifest="$(git_diff_name_status "$base_oid" "$head_oid" | cap_manifest)"; then
        echo "could not list the filtered standardize review scope" >&2
        exit 2
    fi
    if [ -z "$filtered_manifest" ]; then
        # A pristine template update still needs an application review. Do not
        # let the exclusion turn a non-empty change into the clean empty scope
        # the ordinary resolver correctly refuses.
        standardize_excluded_paths=()
        standardize_exclude_pathspecs=()
        standardize_fallback=true
        if ! filtered_manifest="$(git_diff_name_status "$base_oid" "$head_oid" | cap_manifest)" ||
            [ -z "$filtered_manifest" ]; then
            echo "the full standardize review diff could not be restored" >&2
            exit 2
        fi
        scope="${scope} Frozen-render exclusions would empty the scope, so the full diff is retained under the standardize profile."
    else
        scope="${scope} Review profile: standardize release ${standardize_release}; pristine template files are excluded using the supplied frozen-render bundle."
    fi
    if [ "$standardize_fallback" != true ] &&
        [[ "$filtered_manifest" == *$'\n... (manifest truncated at 200 entries; re-enumerate with git for the full set)' ]]; then
        echo "standardize profile refuses review scopes over 200 entries while pristine-file exclusions are active; narrow the committed diff and retry" >&2
        exit 2
    fi
    manifest="$filtered_manifest"
}

# ── Embedded diff (harmon-init#1843) ────────────────────────────────────────
# A finder that is denied shell execution cannot collect the diff itself, so
# the runner collects it and puts it in the prompt. Every failure here exits
# non-zero: a diff that could not be produced must never read as an empty one.
refuse_review_diff() {
    echo "could not produce the diff to review: $1" >&2
    exit 2
}

# Append one labelled part of the scope to the raw stream. $1 — scratch
# directory, $2 — label, the rest — `git diff` arguments naming the part.
append_review_diff() {
    local dir="$1" label="$2"
    shift 2
    printf '#part %s\n' "$label" >>"$dir/raw" || refuse_review_diff "$label"
    git_diff_review_scope "$@" >>"$dir/raw" || refuse_review_diff "$label"
}

# The working-tree half. Staged and unstaged changes stay separate, matching
# the two status columns of the manifest: a combined diff against HEAD would
# show nothing for a change that is staged and then undone in the worktree.
collect_worktree_diff() {
    local dir="$1" path status status_now
    # A conflicted file has no ordinary diff, and some conflicts show no content.
    git -c core.quotePath=true ls-files --unmerged >"$dir/unmerged" ||
        refuse_review_diff "could not read the index"
    [ ! -s "$dir/unmerged" ] ||
        refuse_review_diff "the working tree has unresolved conflicts; finish or abort the merge first:
$(cut -f2 "$dir/unmerged" | sort -u)"
    append_review_diff "$dir" "Uncommitted changes, staged" --cached
    append_review_diff "$dir" "Uncommitted changes, unstaged"
    git ls-files --others --exclude-standard -z >"$dir/untracked" ||
        refuse_review_diff "could not list untracked files"
    printf '#part Uncommitted changes, untracked files\n' >>"$dir/raw"
    # In a UTF-8 locale, `read` takes the NUL after a name that ends in an
    # unfinished sequence as part of that name, and loses the next one.
    (
        export LC_ALL=C
        while IFS= read -r -d '' path; do
            # Git has no diff for a nested repository, which it lists as one
            # directory, and `--no-index` follows a link that leads to a directory.
            if [ "${path%/}" != "$path" ] || { [ -L "$path" ] && [ -d "$path" ]; }; then
                printf -- '- %q\n' "$path" >>"$dir/nested" || refuse_review_diff "$path"
                continue
            fi
            # A bare `-` would mean standard input.
            [ "$path" != - ] || path=./-
            # Exit 1 means "differs", but some errors exit 1 as well, with no diff.
            status=0
            git_diff_fixed --no-index -- /dev/null "$path" >"$dir/one" || status=$?
            [ "$status" -eq 1 ] && [ -s "$dir/one" ] ||
                refuse_review_diff "could not read the untracked file $path"
            cat "$dir/one" >>"$dir/raw" || refuse_review_diff "$path"
        done <"$dir/untracked"
    ) || exit 2
    # The manifest was read before the diff. A tree that moved in between
    # would pair one state's file list with another state's content.
    status_now="$(git_status_porcelain)" || refuse_review_diff "git status failed"
    [ "$status_now" = "$review_status" ] ||
        refuse_review_diff "the working tree changed while its diff was being collected; leave it alone and run the review again (a TMPDIR inside the checkout also causes this)"
}

# Bound the raw stream at file boundaries: awk reads it twice, first to size
# each file's section, then to print the sections that fit. A file that does
# not fit is skipped rather than ending the embed, so one huge lockfile cannot
# hide everything after it. Only when no file fits is one cut, at a line
# boundary. What is skipped, cut, or binary is listed in `omitted` and `binary`
# by the paths of its section header, as git wrote them.
bound_review_diff() {
    local dir="$1" max="$2" status=0
    local note="Any shown here appear as '�', and a NUL byte as '?'. A change in such bytes may be invisible here, so read such a file directly."
    # NUL cannot travel through awk or a shell variable.
    LC_ALL=C tr '\000' '?' <"$dir/raw" >"$dir/stream" || refuse_review_diff "could not prepare it"
    cmp -s "$dir/raw" "$dir/stream" || review_diff_replaced="$note"
    # The Codex CLI refuses a prompt that is not valid UTF-8. Replace such bytes
    # before anything is measured, because the replacement takes more bytes.
    if command -v node >/dev/null 2>&1; then
        # 64 means "some bytes were replaced"; node itself never exits with it.
        node -e '
const fs = require("node:fs")
const [input, output] = process.argv.slice(1)
const bytes = fs.readFileSync(input)
const text = new TextDecoder("utf-8", { ignoreBOM: true }).decode(bytes)
fs.writeFileSync(output, text)
process.exitCode = Buffer.from(text).equals(bytes) ? 0 : 64
' "$dir/stream" "$dir/text" || status=$?
        case "$status" in
        0) ;;
        64) review_diff_replaced="$note" ;;
        *) refuse_review_diff "node could not check its text (exit $status)" ;;
        esac
        mv "$dir/text" "$dir/stream" || refuse_review_diff "could not write its text"
    else
        echo "Note: node is not installed, so the diff cannot be checked for bytes that are not valid UTF-8; the Codex CLI refuses a prompt that holds any." >&2
    fi
    (
        cd "$dir" || exit 1
        LC_ALL=C awk -v max="$max" '
            NR == FNR {
                if (/^#part /) { label = substr($0, 7); next }
                if (/^diff --git /) {
                    name[++n] = substr($0, 12)
                    part[n] = label
                }
                size[n] += length($0) + 1
                if (/^Binary files /) binary[n] = 1
                next
            }
            FNR == 1 {
                for (i = 1; i <= n; i++) {
                    if (max > 0 && total + size[i] > max) continue
                    keep[i] = 1
                    kept++
                    total += size[i]
                }
                cutting = (n > 0 && !kept)
                current = 0
            }
            /^#part / { label = substr($0, 7); next }
            {
                if (/^diff --git /) current++
                if (cutting) {
                    if (current > 1 || stopped || used + length($0) + 1 > max) { stopped = 1; next }
                } else if (!keep[current]) next
                if (label != shown) { print "# " label; shown = label }
                used += length($0) + 1
                print
            }
            END {
                for (i = 1; i <= n; i++) {
                    where = " [" part[i] "]"
                    if (cutting && i == 1 && used > 0)
                        print "- cut after " used " of " size[i] " bytes: " name[i] where >"omitted"
                    else if (!keep[i])
                        print "- left out (" size[i] " bytes): " name[i] where >"omitted"
                    if (binary[i] && (keep[i] || (cutting && i == 1))) print "- " name[i] where >"binary"
                }
                print n + 0, (cutting ? (used > 0) : kept + 0), used + 0 >"stats"
            }
        ' stream stream >embed
    ) || refuse_review_diff "could not bound it"
}

# Collect and bound the diff for the resolved scope. $1 — an existing scratch
# directory the caller owns and removes, $2 — the byte ceiling (0: no bound).
# Sets review_diff_text (the diff), review_diff_token (its content hash, used
# as the delimiter: a diff cannot contain its own hash), review_diff_stats
# ("<files> <embedded files> <bytes>"), one list per kind of gap
# (review_diff_omitted, _binary, _nested), and review_diff_replaced, a note
# that is empty unless bytes were replaced.
embed_review_diff() {
    local dir="$1" max="$2"
    review_diff_replaced=""
    : >"$dir/raw" && : >"$dir/omitted" && : >"$dir/binary" && : >"$dir/nested" ||
        refuse_review_diff "cannot write to the scratch directory"
    # The working-tree half goes first: it is usually the smaller and newer
    # one, so a large committed half must not use up the ceiling before it.
    case "$review_diff_spec" in
    worktree | both:*) collect_worktree_diff "$dir" ;;
    esac
    case "$review_diff_spec" in
    base:* | both:*)
        append_review_diff "$dir" "Committed changes, ${review_diff_spec#*:}...HEAD" \
            "$review_diff_from" "$review_diff_to"
        ;;
    commit:*)
        append_review_diff "$dir" "Commit ${review_diff_spec#*:}" \
            "$review_diff_from" "$review_diff_to"
        ;;
    esac
    bound_review_diff "$dir" "$max"
    review_diff_stats="$(cat "$dir/stats")"
    review_diff_nested="$(cat "$dir/nested")"
    case "$review_diff_stats" in
    '0 '*) refuse_review_diff "git shows no diff for the files in the manifest${review_diff_nested:+; it cannot show the content of:
$review_diff_nested}" ;;
    *' 0 '*) refuse_review_diff "a ceiling of $max bytes is too small to embed any of it" ;;
    esac
    review_diff_omitted="$(cat "$dir/omitted")"
    review_diff_binary="$(cat "$dir/binary")"
    review_diff_text="$(cat "$dir/embed")"
    review_diff_token="$(git hash-object --no-filters --stdin <"$dir/embed")" ||
        refuse_review_diff "could not derive its delimiter"
}
