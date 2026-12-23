#!/usr/bin/env bash
# test-template-independence.sh — keep generated output free of the maintainer's
# personal dotfiles repo (AGENTS.md, "Hard Rules"; harmon-init#551).
#
# harmon-init, harmon-devkit, and harmon-infra are independent of harmon-dotfiles
# and chezmoi. The permitted coupling is one-way and optional: harmon-dotfiles may
# pull from them at a pinned tag; they never point back. A consumer has no access
# to that repo, so a shipped mention of it is one of three failures — rationale
# they cannot read, a pointer that means nothing to them, or (worst) a claim that
# a personal repo is authoritative for content this template owns.
#
# This is a written invariant made enforceable. Intent that is only remembered
# drifts back: all five references this replaces were added in good faith.
#
# SCOPE IS DELIBERATE. It covers what reaches a consumer: template/, plus the
# consumer-facing text in copier.yml (question help, _message_after_copy, _tasks).
# It does NOT cover the whole repo, because root-only mentions ship to nobody and
# create no dependency — .devcontainer/related-repos.txt, managed-repositories.yml,
# the "related repos" tables, the sibling-repo grants in .claude/settings.json, and
# the Hard Rule's own text all name harmon-dotfiles legitimately. A repo-wide guard
# would fail on the rule that motivates it.
#
# It guards a second kind of dependency a consumer cannot satisfy
# (harmon-init#1240): a path to a script the generated repository does not have.
# The dev-flow runtime scripts arrive with the vendored skills, never under
# scripts/, so shipped text must not name them there, and every asset path the
# vendored skills name must exist in the vendored tree.
#
# ROOT-ONLY: a generated repo has no template/ and never runs this check.
set -euo pipefail
cd "$(dirname "$0")/.."

# Case-insensitive — a capitalized "Chezmoi" in prose ships just the same. No
# grep -P and no \b: BSD grep has neither, and these tokens need no anchors.
#
# The third alternative catches a hardcoded path into somebody's dotfiles
# CHECKOUT (~/.dotfiles/..., $HOME/.dotfiles/...) — the leak this guard first
# missed: the devcontainer guide named `~/.dotfiles/.functions` long after the
# repo name was gone, so the two names alone reported independence while a
# pointer to the maintainer's layout still shipped.
#
# It is deliberately the PATH and not the word "dotfiles". A generated project
# may legitimately discuss a consumer's own dotfiles, and banning the English
# word would fail on text that breaks no invariant. What must never ship is an
# absolute path into a particular person's dotfiles tree.
PATTERN='harmon-dotfiles|chezmoi|/\.dotfiles'

# What a consumer receives. Read as whole lines throughout: paths under template/
# carry jinja conditionals, so they contain spaces and brackets.
TARGETS="
template
copier.yml
"

fail=0
scanned=0
while IFS= read -r target; do
    [ -n "$target" ] || continue
    [ -e "$target" ] || {
        echo "FAIL: expected scan target is missing: ${target}" >&2
        fail=1
        continue
    }
    scanned=$((scanned + 1))

    # Contents. -I skips binaries, -l prints each offending path once; the
    # follow-up grep shows the lines so the failure is actionable.
    while IFS= read -r file; do
        [ -n "$file" ] || continue
        echo "FAIL: ${file} references harmon-dotfiles, chezmoi, or a personal dotfiles path" >&2
        grep -nEi "$PATTERN" "$file" | sed 's/^/      /' >&2
        fail=1
    done < <(grep -rlIEi "$PATTERN" "$target" 2>/dev/null || true)

    # Paths. Chezmoi machinery is named, not written: an empty .chezmoiignore or
    # .chezmoiexternal.toml has no contents for the scan above to match.
    while IFS= read -r path; do
        [ -n "$path" ] || continue
        echo "FAIL: ${path} — chezmoi/dotfiles machinery must not ship to consumers" >&2
        fail=1
    done < <(find "$target" \( -iname '*chezmoi*' -o -iname '*harmon-dotfiles*' \) -print)

    # Symlink TARGETS. copier.yml sets _preserve_symlinks, so a link under
    # template/ is emitted into generated repos still a link — and the target is
    # where the dependency lives. Neither scan above sees it: `grep -r` does not
    # read link targets (that is -R, which we must not use here — it would
    # follow a link out of the tree and scan whatever it lands on), and
    # `find -iname` matches only the link's own name. Read the target directly.
    while IFS= read -r link; do
        [ -n "$link" ] || continue
        dest=$(readlink "$link") || continue
        [ -n "$dest" ] || continue
        if grep -qEi "$PATTERN" <<<"$dest"; then
            echo "FAIL: ${link} is a symlink to ${dest}" >&2
            fail=1
        fi
    done < <(find "$target" -type l -print)
done <<EOF
$TARGETS
EOF

if [ "$fail" -ne 0 ]; then
    echo "template independence: generated output must not reference harmon-dotfiles, chezmoi, or a personal dotfiles checkout" >&2
    echo "  state the rationale in harmon-init rather than citing that repo, and drop the name" >&2
    echo "  where it is only a pointer (AGENTS.md, \"Hard Rules\")" >&2
    exit 1
fi
echo "template independence OK: ${scanned} consumer-facing target(s) name no personal dotfiles repo, path, or chezmoi"

# --- Runtime script paths (harmon-init#1240) ---------------------------------
SKILLS=.claude/skills

# The names come from the packages that carry the runtime, so a script added
# there is covered at the next pin bump. test-result-schemas.sh is left out: the
# template ships its own scripts/test-result-schemas.sh.
runtime_scripts=$(
    for package in dev-flow-support orchestrate review; do
        for path in "$SKILLS/$package"/assets/*.sh "$SKILLS/$package"/assets/*.mjs; do
            [ ! -f "$path" ] || printf '%s\n' "${path##*/}"
        done
    done | grep -vx 'test-result-schemas.sh' | sort -u
)
for expected in devflow-policy.mjs dev-flow-exit.mjs render-dev-flow.sh dev-flow-monitor.sh round-push.sh; do
    grep -qx "$expected" <<<"$runtime_scripts" || {
        echo "FAIL: ${expected} is in none of the vendored runtime packages under ${SKILLS}; update this check" >&2
        exit 1
    }
done

# Turn script names on stdin into a pattern for scripts/<name>.
root_path_pattern() {
    printf '(^|[^A-Za-z0-9_-])scripts/(%s)([^A-Za-z0-9_-]|$)' "$(sed 's/\./\\./g' | paste -sd '|' -)"
}
any_script=$(root_path_pattern <<<"$runtime_scripts")
not_the_reader=$(grep -vx 'devflow-policy.mjs' <<<"$runtime_scripts" | root_path_pattern)

while IFS= read -r file; do
    [ -n "$file" ] || continue
    pattern=$any_script
    case "$file" in
    # These look for harmon-init's own reader first and then for the vendored
    # copies, so they work without the first path. Their tests cover that order.
    # tier-ladder.mjs only explains harmon-init's reader in a comment.
    'template/scripts/[% if use_codex_review %]codex-review.sh[% endif %]' | \
        'template/scripts/[% if use_codex_review %]test-codex-review.sh[% endif %]' | \
        "template/scripts/[% if project_management == 'github' %]classification-reconcile.mjs[% endif %]" | \
        "template/scripts/[% if project_management == 'github' %]test-classification-reconcile.sh[% endif %]" | \
        template/scripts/lib/tier-ladder.mjs) pattern=$not_the_reader ;;
    esac
    hits=$(grep -nE "$pattern" "$file" || true)
    [ -n "$hits" ] || continue
    echo "FAIL: ${file} names a dev-flow runtime script under scripts/, where a generated repository has none" >&2
    sed 's/^/      /' <<<"$hits" >&2
    fail=1
done < <(grep -rlIE "$any_script" template copier.yml || true)

# Every asset path in the vendored documents. The segment before assets/ names
# the package. A bare assets/<file>, or one behind a variable or a <placeholder>,
# names none, so some package has to carry it.
paths_checked=0
while IFS=: read -r file path; do
    [ -n "$path" ] || continue
    asset=${path#*assets/}
    asset=${asset%.}
    package=${path%%assets/*}
    package=${package%/}
    package=${package##*/}
    case "$asset" in
    '' | *'<'* | *'*'* | *'$'*) continue ;; # a pattern, not a file
    esac
    # The one path that is about another repository: standardize-repo names the
    # older skill's gate for a target that has not moved to integrate yet.
    [ "$package/assets/$asset" != shepherd/assets/readiness-gate.sh ] || continue
    paths_checked=$((paths_checked + 1))
    case "$package" in
    '' | *[!a-z0-9-]*) set -- "$SKILLS"/*/assets/"$asset" ;;
    *) set -- "$SKILLS/$package/assets/$asset" ;;
    esac
    [ ! -e "$1" ] || continue
    echo "FAIL: ${file} names ${path}, which is not under ${SKILLS}" >&2
    fail=1
done < <(grep -roE --include='*.md' '[A-Za-z0-9_./<>${}*-]*assets/[A-Za-z0-9_./<>${}*-]+' "$SKILLS" .claude/agents | sort -u)

if [ "$paths_checked" -eq 0 ] || [ ! -d .claude/agents ]; then
    echo "FAIL: no vendored agents, or no asset path in the vendored documents; the scan is broken" >&2
    fail=1
fi
if [ "$fail" -ne 0 ]; then
    echo "runtime script paths: name the vendored copy (${SKILLS}/<package>/assets/<file>) in shipped text;" >&2
    echo "  a path a vendored skill gets wrong is fixed in harmon-devkit, not in the vendored copy" >&2
    exit 1
fi
echo "runtime script paths OK: shipped text names none under scripts/; ${paths_checked} vendored asset path(s) resolve"
