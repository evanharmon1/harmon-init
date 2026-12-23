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
# The scripts of the vendored skills are never under scripts/, and an explicit
# path to one, in shipped text or in a vendored document, has to exist.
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

# --- Script paths of the vendored skills (harmon-init#1240) ------------------
SKILLS=.claude/skills
SHIPPED='template copier.yml'

managed_names() { sed -n 's/^# managed: *//p' "$1" | tr -d ' ' | tr ',' '\n'; }
packages=$(managed_names "$SKILLS/.SKILLS_PROVENANCE")
agents=$(managed_names .claude/agents/.AGENTS_PROVENANCE)

# grep, where finding nothing is fine and an unreadable file is a failure.
scan() {
    local status=0
    grep "$@" || status=$?
    [ "$status" -lt 2 ] || echo "FAIL: could not read every file this check covers" >&2
    [ "$status" -lt 2 ]
}

# The scripts the packages carry, except names the template ships itself.
script_names=$(
    for package in $packages; do
        for path in "$SKILLS/$package"/assets/*.sh "$SKILLS/$package"/assets/*.mjs "$SKILLS/$package"/assets/*.py; do
            [ ! -f "$path" ] || printf '%s\n' "${path##*/}"
        done
    done | sort -u | grep -vxF -f <(find template/scripts -type f | sed -e 's/\[%[^]]*%\]//g' -e 's/\.jinja$//' -e 's#.*/##') || true
)
[ -n "$script_names" ] || {
    echo "FAIL: found no script in the managed packages under ${SKILLS}/<package>/assets" >&2
    exit 1
}
root_path() { printf '(^|[^A-Za-z0-9_-])scripts/(%s)([^A-Za-z0-9_-]|$)' "$(sed 's/\./\\./g' | paste -sd '|' -)"; }

# Rule 1: shipped text names none of them under scripts/. The files excluded for
# the policy reader look for harmon-init's own copy first and then for the
# vendored one, or (tier-ladder.mjs) only mention it in a comment.
reader=devflow-policy.mjs
hits=$(
    scan -rnIE "$(grep -vx "$reader" <<<"$script_names" | root_path)" $SHIPPED &&
        scan -rnIE --exclude='*codex-review.sh*' --exclude='*classification-reconcile.*' --exclude='tier-ladder.mjs' \
            "$(root_path <<<"$reader")" $SHIPPED
)
if [ -n "$hits" ]; then
    echo "FAIL: shipped text names a vendored script under scripts/; name ${SKILLS}/<package>/assets/<file>:" >&2
    printf '%s\n' "$hits" >&2
    fail=1
fi

# Rule 2: an explicit <package>/assets/<file> path exists, in shipped text and in
# the managed skills and agents. A trailing [*<$] marks a pattern, not a file.
# The template's test scripts are left out: they name files of their fixtures.
documents=$(
    for package in $packages; do echo "$SKILLS/$package/SKILL.md"; done
    for agent in $agents; do echo ".claude/agents/$agent.md"; done
)
asset_path='[a-z0-9-]+/assets/[A-Za-z0-9_./-]+([._/-][*<$])?'
hits=$(
    scan -rnoIE --exclude='*test-*' "$asset_path" $SHIPPED &&
        scan -HnoE "$asset_path" $documents
)
checked=0
while IFS= read -r hit; do
    path=${hit##*:}
    path=${path%.}
    case "$path" in *[*\<$]) continue ;; esac
    grep -qxF "${path%%/*}" <<<"$packages" || continue
    checked=$((checked + 1))
    [ ! -e "$SKILLS/$path" ] || continue
    echo "FAIL: ${hit} is not under ${SKILLS}" >&2
    fail=1
done <<<"$hits"

[ -n "$agents" ] && [ "$checked" -gt 0 ] || {
    echo "FAIL: no managed agent, or no asset path found to check" >&2
    fail=1
}
[ "$fail" -eq 0 ] || exit 1
echo "vendored script paths OK: none named under scripts/; ${checked} explicit asset path(s) exist"
