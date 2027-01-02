#!/usr/bin/env bash
# test-template-update.sh — verify `copier update` on a generated repo is safe.
#
# Asserts that, going from one template version to the next:
#   - template improvements are delivered (incl. a NEW README section merging in),
#   - a repo's own edits to a template file survive (three-way merge), so repos
#     can be customized normally without an extension-file dance,
#   - _skip_if_exists files (CHANGELOG.md, related-repos.txt) are NOT merged,
#   - a recorded CodeRabbit `automatic` trigger and its config survive,
#   - first-run _tasks do NOT re-run (no spurious scaffold commit / re-init),
#   - no merge conflicts or .rej files are left behind.
#
# Like test-template.sh, this tests the CURRENT working tree: it builds a throwaway
# tagged git "template source" from the working tree (copier update needs the
# recorded _commit to be a resolvable version tag, so HEAD/dirty refs won't do).
set -euo pipefail

validation_scope="${1:-full}"
case "$validation_scope" in
full | renovate-config) ;;
*)
    echo "Unknown validation scope: ${validation_scope}" >&2
    exit 2
    ;;
esac

# Copier clones the template into a TemporaryDirectory; a large diff (the
# foreman-v2 strip deletes >100 files) trips git auto-gc in that clone, and
# the detached gc process is still writing .git/objects when Python's
# cleanup rmtrees the dir — "OSError: Directory not empty: 'objects'",
# reproducible on CI's slower disks. Kill auto-gc for every git this test
# spawns (GIT_CONFIG_* env is inherited by copier's git subprocesses).
export GIT_CONFIG_COUNT=2
export GIT_CONFIG_KEY_0=gc.auto GIT_CONFIG_VALUE_0=0
export GIT_CONFIG_KEY_1=gc.autoDetach GIT_CONFIG_VALUE_1=false

repo_root="$(cd "$(dirname "$0")/.." && pwd)"

# Per-job temp root. `task test:template:all` runs this test concurrently with
# six profile renders, and every job's subprocesses — copier's own
# `copier._vcs.clone.*` dirs above all — drop scratch directories straight into
# the shared $TMPDIR. Owning a private root and pointing TMPDIR at it means no
# sibling job can create, write, or remove a path this job holds: isolation by
# construction rather than by unique naming, and one `rm -rf` reclaims all of
# it. See issue #476.
job_tmp="$(mktemp -d -t harmon-init-update-XXXXXX)"
trap 'rm -rf "$job_tmp"' EXIT
TMPDIR="$job_tmp/tmp"
export TMPDIR
mkdir -p "$TMPDIR"

# Fixtures live beside $TMPDIR, not inside it, so tool scratch never lands in
# the template source or the generated repo this test asserts over.
work="$job_tmp/work"
mkdir -p "$work"

have() { command -v "$1" >/dev/null 2>&1; }
for t in copier git rsync; do
    if ! have "$t"; then
        if [ -n "${GITHUB_ACTIONS:-}" ]; then
            echo "FAIL: required tool '$t' is not installed in CI" >&2
            exit 1
        fi
        echo "SKIP: '$t' not installed — skipping update test"
        exit 0
    fi
done

fail=0
err() {
    echo "FAIL: $*" >&2
    fail=1
}

tmpl="$work/template"
gen="$work/gen"
gitq() { git -C "$1" -c user.email=t@t.co -c user.name=t -c commit.gpgsign=false "${@:2}"; }

# has_access REPO NAME — all three agent files carry NAME's paths (#2279).
has_access() {
    local repo="$1" name="$2" up
    for up in ../ ../../../ ../../../../../; do
        jq -e --arg p "${up}${name}" '.permissions.additionalDirectories | index($p) != null' \
            "$repo/.claude/settings.json" >/dev/null 2>&1 || return 1
        jq -e --arg p "${up}${name}" '.context.includeDirectories | index($p) != null' \
            "$repo/.gemini/settings.json" >/dev/null 2>&1 || return 1
        grep -Fxq "  \"../${up}${name}\"," "$repo/.codex/config.toml" 2>/dev/null || return 1
    done
}

# 1. Tagged old template source from the last release before use_coderabbit.
#    Keep this fixed migration fixture: a moving merge base would stop
#    representing legacy answers as soon as this change lands on main.
mkdir -p "$tmpl"
legacy_ref=v4.4.0
legacy_commit=617a309bdf1743cb3e258eaf75deae234178a52d
if git -C "$repo_root" rev-parse --verify --quiet "$legacy_ref^{commit}" >/dev/null; then
    legacy_source="$legacy_ref"
elif git -C "$repo_root" rev-parse --verify --quiet "$legacy_commit^{commit}" >/dev/null; then
    legacy_source="$legacy_commit"
else
    echo "FAIL: legacy migration fixture $legacy_ref ($legacy_commit) is unavailable" >&2
    exit 1
fi
git -C "$repo_root" archive --format=tar --output="$work/main.tar" "$legacy_source"
tar -xf "$work/main.tar" -C "$tmpl"
git -C "$tmpl" init -q
gitq "$tmpl" add -A
gitq "$tmpl" commit -qm base
git -C "$tmpl" tag v0.0.1

# 2. Generate a repo from v0.0.1. git_init=false so copier's own init+commit
#    _tasks don't run — the test controls git state itself.
copier copy "$tmpl" "$gen" --vcs-ref=v0.0.1 --trust --defaults \
    --data project_name="Update Test" --data project_slug="update-test" \
    --data github_org="someorg" --data project_type="iac" \
    --data git_init=false --data github_remote_create=false \
    --data github_release_init=false --data run_task_install=false \
    --data bunch_add=false --data obsidian_project_add=false >"$work/copy.log" 2>&1 ||
    {
        echo "FAIL: copier copy failed — output follows" >&2
        cat "$work/copy.log" >&2
        exit 1
    }
[ -f "$gen/.coderabbit.yaml" ] || {
    echo "FAIL: use_coderabbit=true did not render .coderabbit.yaml" >&2
    exit 1
}
! grep -q '^use_coderabbit:' "$gen/.copier-answers.yml" || {
    echo "FAIL: legacy answers unexpectedly contain use_coderabbit" >&2
    exit 1
}
git -C "$gen" init -q
gitq "$gen" add -A
gitq "$gen" commit -qm "initial scaffold"

# 3. Customize the repo the NORMAL way: edit a template-owned file in place
#    (add a project task) and a one-time seed (README).
#
#    The task is inserted just after `tasks:` rather than appended at EOF, and
#    that placement is load-bearing. A repo edit sitting immediately after the
#    file's final line is ADJACENT to whatever the template changes at the tail,
#    and git conflicts on adjacent hunks — so an EOF append made this test fail
#    for ANY template change to the last task in the Taskfile, no matter how
#    correct that change was. That is git's merge behaviour, not a template
#    defect, and gating on it means the last task can never be edited again.
#    Inserting into the body still exercises exactly what this step is for:
#    a repo edit to a template-owned file surviving three-way merge.
awk '
    { print }
    !done && /^tasks:$/ {
        print ""
        print "  deploy:"
        print "    desc: project-specific task added in the repo"
        print "    cmds:"
        print "      - echo deploying"
        done = 1
    }
' "$gen/Taskfile.yml" >"$work/Taskfile.yml" && mv "$work/Taskfile.yml" "$gen/Taskfile.yml"
grep -q 'project-specific task added in the repo' "$gen/Taskfile.yml" ||
    err "fixture failed to insert the repo's own task — no 'tasks:' line matched"
echo "- repo-owned changelog entry" >>"$gen/CHANGELOG.md"
# The repo's own sibling list, which an update must leave alone (#2346).
related_list=".devcontainer/related-repos.txt"
[ -f "$gen/$related_list" ] || err "fixture scaffold has no $related_list"
printf '# repo-owned sibling list\nsomeorg/own-sibling\n' >"$gen/$related_list"
cp "$gen/$related_list" "$work/consumer-related-repos.txt"
gitq "$gen" add -A
gitq "$gen" commit -qm customize
before="$(git -C "$gen" rev-list --count HEAD)"

# A consumer may already use the cross-industry .agents standard. Adding
# portable compatibility support must merge into that directory, never ask
# Copier to replace the directory with a symlink.
mkdir -p "$gen/.agents/skills/consumer-local"
printf '%s\n' consumer-owned >"$gen/.agents/skills/consumer-local/SKILL.md"
gitq "$gen" add -A
gitq "$gen" commit -qm "add portable consumer skill"
before="$(git -C "$gen" rev-list --count HEAD)"

# 4. Replace the source with the current working tree and ship it as v0.0.2.
#    devcontainer.env is local-only; __pycache__/.foreman are runtime artifacts.
#    Then improve a template-owned file, ADD a README section (should flow in
#    via three-way merge — README is NOT skip_if_exists), and change CHANGELOG
#    (must NOT flow — it is _skip_if_exists).
rsync -a --delete \
    --exclude=.git --exclude=.task --exclude=.venv --exclude=node_modules \
    --exclude=.worktrees --exclude=dist --exclude=__pycache__ \
    --exclude=.foreman --exclude=devcontainer.env "$repo_root/" "$tmpl/"
printf '\n# update-test marker\n' >>"$tmpl/template/scripts/lint-hygiene.sh"
printf '\n## Template Added Section\n\nnew template content\n' >>"$tmpl/template/README.md.jinja"
printf '\ntemplate-changed-changelog\n' >>"$tmpl/template/CHANGELOG.md.jinja"
printf 'someorg/template-changed-sibling\n' >>"$tmpl/template/[% if devcontainer %].devcontainer[% endif %]/related-repos.txt"
gitq "$tmpl" add -A
gitq "$tmpl" commit -qm v0.0.2
git -C "$tmpl" tag v0.0.2

# 5. Update the generated repo.
# Keep copier's own output: when this fails in CI, "copier update failed" alone
# is not enough to diagnose it, and the failure is not always reproducible
# locally (copier version, git config, and checkout differences all matter).
if ! (cd "$gen" && copier update --trust --defaults \
    --data use_claude_review=true \
    --data claude_review_actor_id=295644852 \
    --data 'claude_review_actor_login=evanharmon1-ci[bot]') >"$work/update.log" 2>&1; then
    err "copier update failed — output follows"
    sed 's/^/    /' "$work/update.log" >&2
fi

# Consumer-owned Node allowances survive a real update byte-for-byte.
# Use the current source rather than extending the legacy migration fixture.
node_gen="$work/node"
if ! copier copy "$tmpl" "$node_gen" --vcs-ref=v0.0.2 --trust --defaults \
    --data project_name="Allowance Update Test" --data project_slug=allowance-update-test \
    --data project_type=web-app --data git_init=false --data run_task_install=false \
    --data license=private --data author_first_name=Alex --data author_last_name=River \
    --data author_full_name="Alex R. River" --data author_email=alex@example.org \
    --data author_url=https://alex.example.org --data author_git_provider_username=alex-river \
    --data organization="Example Company" --data organization_url=https://example.org \
    --data organization_email=team@example.org \
    --data use_coderabbit=true --data coderabbit_review_trigger=automatic \
    --data github_remote_create=false --data github_release_init=false \
    --data bunch_add=false --data obsidian_project_add=false >"$work/node-copy.log" 2>&1; then
    err "Node allowance preservation fixture failed to render"
    cat "$work/node-copy.log" >&2
else
    jq -e '.allowances == []' "$node_gen/.security-audit-allowances.json" >/dev/null ||
        err "Node allowances were not seeded empty"
    # The copy ran the tasks, so the default siblings are reachable (#2279).
    for name in harmon-init harmon-devkit; do
        has_access "$node_gen" "$name" || err "copy did not give the agents access to $name"
    done
    # The repo's own list entry, synced, and an entry added by hand.
    printf 'someorg/own-sibling\n' >>"$node_gen/.devcontainer/related-repos.txt"
    "$node_gen/scripts/sync-agent-access.sh" >/dev/null || err "sync:agent-access failed in the generated repo"
    jq '.permissions.additionalDirectories += ["../hand-added"]' "$node_gen/.claude/settings.json" >"$work/settings.json" &&
        cp "$work/settings.json" "$node_gen/.claude/settings.json"
    printf '{"allowances":[],"consumer_note":"reviewed decisions stay here"}\n' >"$node_gen/.security-audit-allowances.json"
    cp "$node_gen/.security-audit-allowances.json" "$work/consumer-allowances.json"
    yq -o=json '.' "$node_gen/.copier-answers.yml" >"$work/identity-copy.json"
    # Not the default, so losing the answer would show after the update (#1913).
    grep -qx 'coderabbit_review_trigger: automatic' "$node_gen/.copier-answers.yml" ||
        err "copy did not record coderabbit_review_trigger: automatic"
    yq -o=json '.reviews.auto_review' "$node_gen/.coderabbit.yaml" | jq -e '.enabled and .drafts' >/dev/null ||
        err "coderabbit_review_trigger=automatic did not render automatic reviews"
    cp "$node_gen/.coderabbit.yaml" "$work/automatic-coderabbit.yaml"
    # Repo-owned checklist items survive copier update untouched (including one
    # placed BEFORE the first cataloged checkbox) and pass
    # test-checklist-classes.sh without editing checklist-classes.json (#2024).
    awk '
        { print }
        !done && /^## 1\. Local setup$/ {
            print ""
            print "- [ ] <!-- repo-owned --> Pre-catalog repo-owned launch step"
            done = 1
        }
    ' "$node_gen/docs/CHECKLIST.md" >"$work/CHECKLIST.md" &&
        mv "$work/CHECKLIST.md" "$node_gen/docs/CHECKLIST.md"
    cat >>"$node_gen/docs/CHECKLIST.md" <<'EOF'

## 6. Repo-specific setup

- [ ] <!-- repo-owned --> Enable Cloudflare Terraform state
- [x] <!-- repo-owned --> Verify repo-specific launch step
EOF
    git -C "$node_gen" init -q
    gitq "$node_gen" add -A
    gitq "$node_gen" commit -qm "customize Node allowances"
    printf '{"allowances":[],"template_note":"must not overwrite consumer"}\n' >"$tmpl/template/[% if use_node %].security-audit-allowances.json[% endif %]"
    printf 'someorg/later-sibling\n' >>"$tmpl/template/[% if devcontainer %].devcontainer[% endif %]/related-repos.txt"
    awk '
        { print }
        !done && /^## 2\. GitHub repo settings$/ {
            print ""
            print "<!-- update-test checklist marker -->"
            done = 1
        }
    ' "$tmpl/template/docs/CHECKLIST.md.jinja" >"$work/CHECKLIST.md.jinja" &&
        mv "$work/CHECKLIST.md.jinja" "$tmpl/template/docs/CHECKLIST.md.jinja"
    gitq "$tmpl" add -A
    gitq "$tmpl" commit -qm "change allowance seed"
    git -C "$tmpl" tag v0.0.3
    if ! (cd "$node_gen" && copier update --trust --defaults) >"$work/node-update.log" 2>&1; then
        err "Node allowance preservation update failed"
        cat "$work/node-update.log" >&2
    fi
    grep -qx '_commit: v0.0.3' "$node_gen/.copier-answers.yml" || err "Copier update did not move the Node repository to v0.0.3"
    cmp -s "$work/consumer-allowances.json" "$node_gen/.security-audit-allowances.json" ||
        err "Copier update overwrote consumer-owned security allowances"
    grep -Fxq -- '- [ ] <!-- repo-owned --> Pre-catalog repo-owned launch step' "$node_gen/docs/CHECKLIST.md" ||
        err "Copier update lost the repo-owned-first checklist item"
    grep -Fxq -- '- [ ] <!-- repo-owned --> Enable Cloudflare Terraform state' "$node_gen/docs/CHECKLIST.md" ||
        err "Copier update lost the unchecked repo-owned checklist item"
    grep -Fxq -- '- [x] <!-- repo-owned --> Verify repo-specific launch step' "$node_gen/docs/CHECKLIST.md" ||
        err "Copier update lost the checked repo-owned checklist item"
    grep -Fq 'update-test checklist marker' "$node_gen/docs/CHECKLIST.md" ||
        err "Copier update did not merge the template-side checklist change"
    ! grep -q '^<<<<<<<' "$node_gen/docs/CHECKLIST.md" ||
        err "Copier update left conflict markers in docs/CHECKLIST.md"
    if ! (cd "$node_gen" && ./scripts/test-checklist-classes.sh) >"$work/node-checklist.log" 2>&1; then
        err "updated generated repo failed scripts/test-checklist-classes.sh with repo-owned checklist items"
        cat "$work/node-checklist.log" >&2
    fi
    for name in harmon-init harmon-devkit own-sibling; do
        has_access "$node_gen" "$name" || err "Copier update lost the agent access entries for $name"
    done
    jq -e '.permissions.additionalDirectories | index("../hand-added") != null' \
        "$node_gen/.claude/settings.json" >/dev/null || err "Copier update lost the repo's hand-added directory"
    ! grep -rqF later-sibling "$node_gen/.claude" "$node_gen/.gemini" "$node_gen/.codex" ||
        err "Copier update added the template's changed sibling list to the agent files"
    ! grep -rq '^<<<<<<<' "$node_gen/.claude" "$node_gen/.gemini" "$node_gen/.codex" ||
        err "Copier update left conflict markers in the agent files"
    grep -qx 'coderabbit_review_trigger: automatic' "$node_gen/.copier-answers.yml" ||
        err "Copier update lost the recorded coderabbit_review_trigger: automatic"
    cmp -s "$work/automatic-coderabbit.yaml" "$node_gen/.coderabbit.yaml" ||
        err "Copier update changed the automatic .coderabbit.yaml"
    yq -o=json '.' "$node_gen/.copier-answers.yml" >"$work/identity-update.json"
    if ! python3 - "$work/identity-copy.json" "$work/identity-update.json" <<'PYTHON'
import json
import sys

expected = dict(
    author_first_name="Alex", author_last_name="River",
    author_full_name="Alex R. River", author_email="alex@example.org",
    author_url="https://alex.example.org", author_git_provider_username="alex-river",
    organization="Example Company", organization_url="https://example.org",
    organization_email="team@example.org",
)
for filename in sys.argv[1:]:
    with open(filename, encoding="utf-8") as source:
        answers = json.load(source)
    assert {key: answers.get(key) for key in expected} == expected, answers
PYTHON
    then
        err "identity overrides did not persist across copy and update without re-supplying them"
    fi
    grep -Fq 'Example Company' "$node_gen/LICENSE" ||
        err "LICENSE did not retain the overridden organization"

fi

# 6. Assertions.
after="$(git -C "$gen" rev-list --count HEAD)"
[ "$before" = "$after" ] || err "spurious commit on update (before=$before after=$after) — first-run _tasks re-ran"
grep -q 'update-test marker' "$gen/scripts/lint-hygiene.sh" || err "template improvement to a template-owned file was not delivered"
grep -q 'project-specific task added in the repo' "$gen/Taskfile.yml" || err "repo's own edit to Taskfile.yml was lost on update"
grep -q 'Template Added Section' "$gen/README.md" || err "new template README section did not merge into the repo"
grep -q 'repo-owned changelog entry' "$gen/CHANGELOG.md" || err "CHANGELOG.md lost the repo's content"
grep -q '^consumer-owned$' "$gen/.agents/skills/consumer-local/SKILL.md" ||
    err "Copier update replaced or lost an existing .agents/skills directory"
grep -q 'template-changed-changelog' "$gen/CHANGELOG.md" && err "CHANGELOG.md received a template change despite _skip_if_exists"
cmp -s "$work/consumer-related-repos.txt" "$gen/$related_list" ||
    err "Copier update changed the repo's own $related_list despite _skip_if_exists"
# `copier update` runs tasks only in its temporary renders, where the sync is
# gated off, so an existing repo gets nothing from the template's list (#2279).
[ -x "$gen/scripts/sync-agent-access.sh" ] || err "update did not deliver scripts/sync-agent-access.sh"
[ ! -e "$gen/.gemini/settings.json" ] || err "update created .gemini/settings.json"
! grep -qF -e ../harmon-init -e template-changed-sibling "$gen/.claude/settings.json" "$gen/.codex/config.toml" ||
    err "update added agent access entries from the template's list"
[ ! -f "$gen/.coderabbit.yaml" ] || err ".coderabbit.yaml remained after use_coderabbit=false update"
! grep -Fq 'Install the [CodeRabbit app]' "$gen/docs/CHECKLIST.md" ||
    err "CHECKLIST retained CodeRabbit setup after use_coderabbit=false update"
grep -Fq 'Confirm CodeRabbit has no access' "$gen/docs/CHECKLIST.md" ||
    err "CHECKLIST omitted CodeRabbit App-access confirmation after opt-out"
! grep -Fq 'coderabbitai[bot]' "$gen/.github/workflows/claude-review.yml" ||
    err "Claude review retained CodeRabbit trust after use_coderabbit=false update"
# The owner kind (#872). The legacy answers predate github_owner_kind, so this
# update must derive `organization` for an owner that differs from the author,
# record it, and keep the organization-only files. Their template sources were
# renamed to the new condition; the rendered paths did not change, so nothing
# may be deleted or left behind.
grep -qx 'github_owner_kind: organization' "$gen/.copier-answers.yml" ||
    err "update did not record github_owner_kind: organization for a legacy organization repository"
for org_only in .github/workflows/project-automation.yml scripts/setup-github-issue-types.sh; do
    [ -f "$gen/$org_only" ] || err "organization-only $org_only did not survive the update that renamed its template source"
done
markers="$(grep -rl '^<<<<<<<' "$gen" 2>/dev/null | grep -v '/\.git/' || true)"
[ -z "$markers" ] || err "conflict markers left in: $markers"
rejs="$(find "$gen" -name '*.rej' -not -path '*/.git/*' || true)"
[ -z "$rejs" ] || err "copier .rej files left: $rejs"

if [ "$validation_scope" = "renovate-config" ]; then
    # renovate: datasource=npm depName=renovate
    RENOVATE_VALIDATOR_VERSION=45.50.2
    if have npx; then
        (cd "$gen" && npx --yes --package "renovate@${RENOVATE_VALIDATOR_VERSION}" -- renovate-config-validator --strict) ||
            err "updated project renovate.json failed strict validation"
    else
        err "required tool 'npx' is not installed for strict Renovate configuration validation"
    fi
fi

if [ "$fail" -ne 0 ]; then
    echo "test-template-update: FAILED" >&2
    exit 1
fi
if [ "$validation_scope" = "renovate-config" ]; then
    echo "test-renovate-config (update): PASS"
    exit 0
fi
echo "test-template-update: PASS"
