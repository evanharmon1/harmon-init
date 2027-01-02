# Post-Generation Checklist — Harmon Init

<!--
AI AGENTS: This checklist is a human-maintained record for humans to check off.
Do not check, uncheck, rewrite, remove, reorder, normalize, reconcile, or
otherwise update its items based on repository state. Do not try to keep it
consistent with code, configuration, tags, releases, or external services.
Read-only inspection and reporting are allowed when requested, but never mutate
checklist state based on the findings. Only edit a checklist item when the human
user clearly and explicitly asks for that specific checklist update.
-->

This is a static setup guide; checklist items still require manual verification.
Copier re-renders this file; its ticks are not durable configuration state.

Run **`task status:setup`** at any point to audit setup completeness — local
credentials (gh, Codex), GitHub config, toolchain, devcontainer, and dev
environment — against the items below
(✓ done · ✗ missing · ? unknown · – n/a).

Probe state lives in the standing [GitHub configuration status issue](https://github.com/evanharmon1/harmon-init/issues?q=is%3Aissue+is%3Aopen+in%3Abody+%22harmon-github-config-status%22).
Run `task audit:github` for a read-only NDJSON audit, or explicitly publish with
`task audit:github -- --issue`. Human-only rows without a recorded collector
show `collector: not linked`. Optionally add
`--human-collector https://github.com/OWNER/REPO/issues/NUMBER#issuecomment-ID`
to link the `(HUMAN):` collector line. Existing human-action links are preserved
when that option is omitted. Unchanged results retain their dates and
an identical body makes no edit. Standalone `reconcile-id` comments below keep
probed items in the audit's active index; their results live in the issue
without task lists. Their setup and migration guidance remains here as prose. Their setup and migration guidance remains here as prose. Partial probes (reviewer preferences,
ruleset content, language coverage, and Snyk posture) still need the items here.

To add a repository-specific checklist item in a generated repository without
editing `checklist-classes.json`, put `<!-- repo-owned -->` on the checkbox line
(for example, `- [ ] <!-- repo-owned --> Enable Cloudflare Terraform state`).
`task test:checklist-classes` accepts `<!-- repo-owned -->` items in generated
repositories, and `task audit:github` and reconcile probes ignore them. Do not
add a `reconcile-id` comment to a repo-owned item, and do not combine
`<!-- repo-owned -->` with `reconcile-id` on the same line. Harmon Init's own
root and template checklists reject `<!-- repo-owned -->` so template-owned
items stay strictly cataloged.

## 1. Local setup

- [ ] **[human-only]** Probe: Read installed tool versions and the configured git hooks, treating unavailable tools as missing. Write: `task install`. <!-- reconcile-id: root-task-install-brewfile-deps-and-lefth-001 --> `task install` — Brewfile deps, and lefthook git hooks
- [ ] **[human-only]** Probe: Read the exit status from the latest locally recorded verification execution, treating an absent record as unknown. Write: none. <!-- reconcile-id: root-task-verify-passes-locally-002 --> `task verify` passes locally
<!-- Diverges from template/docs/CHECKLIST.md.jinja ON PURPOSE — do not
"reconcile" it. sync-harmon-devkit.yml is root-only harmon-platform glue with no
template twin, so a generated repo really does the manual two-step the template
describes, while harmon-init's bump is automated. Note that NOTHING will tell you
this: the parity gate skips jinja twins, the structure gate checks headings and
tasks rather than prose, and this file is on audit-dogfood.sh's SKIP list. Hence
this comment. -->
- [ ] **[human-only]** Probe: Read .skills-sync.yaml and the vendored skill files, comparing the pin and categories to the required release. Write: `task sync:skills`. <!-- reconcile-id: root-vendored-agent-skills-stay-pinned-sk-003 --> **Vendored agent skills stay pinned**: `.skills-sync.yaml` pins which
      harmon-devkit skill categories this repo vendors into `.claude/skills/`,
      and — when the manifest carries an `agents:` block — which shared
      subagents it vendors into `.claude/agents/`, at the same pinned ref.
      Before applying a harmon-init release, read the sole source of the
      required pin, `_min_harmon_devkit_skills` in that release tag's
      `copier.yml`. With `TAG` set to the harmon-init release tag, read the key
      without cloning harmon-init:
      `gh api "repos/evanharmon1/harmon-init/contents/copier.yml?ref=$TAG" -q .content | base64 -d | grep '^_min_harmon_devkit_skills:'`.
      Its initial `v0.58.0` value records that harmon-init v5.8.1 first
      mirrored the result schemas and validator from harmon-devkit v0.58.0.
      If a repository's current `.skills-sync.yaml` ref is below the declared
      minimum, use the official skills sync: raise the pin to at least that tag,
      run `task sync:skills`, and commit the refreshed skills (and agents, if
      configured) in the same PR as the harmon-init update.
      **In this repo the bump is automated** — publishing a stable
      [harmon-devkit release](https://github.com/evanharmon1/harmon-devkit/releases)
      opens or updates one rolling `bot/sync-harmon-devkit` PR with both
      manifests, the provenance, and the vendored skills already moved in
      lockstep and verified. Review and merge it like any other PR; nothing
      auto-merges. See
      [architecture/ci-cd.md](architecture/ci-cd.md#harmon-devkit-skills-propagation).
      To bump by hand — or to recover a missed dispatch — run
      `task sync:devkit-release -- vX.Y.Z`, which does the same work locally.
      To see the current vendoring state without changing anything, run
      `task skills:status` (add `-- --offline` for an offline snapshot).
      **The fully manual fallback is a two-step, and this repo has TWO
      manifests:** edit `ref` in both `.skills-sync.yaml` **and**
      `template/[% if use_skills_sync %].skills-sync.yaml[% endif %].jinja`,
      then run `task sync:skills` and commit the refreshed `.claude/skills/`
      (and `.claude/agents/`, if the manifest requests agents) in the same PR. `task sync:skills` reads only the root manifest, so editing
      just that one leaves the template shipping the old pin to generated repos
      — and the next automated run aborts with `pin disagreement` until someone
      reconciles them by hand. Only this fully manual route has that trap: the
      workflow and `task sync:devkit-release` both write both manifests.
      **Both mistakes are caught, by different gates.** Editing the *root*
      manifest without re-syncing fails `verify:skills` in CI and
      `verify:skills:offline` pre-push. Editing *only the template* manifest is
      invisible to those two — they read the root manifest, whose pin still
      matches the provenance — so `task test:skills-pin-parity` (in `verify` and
      CI) compares the two pins directly and fails on disagreement.
      Renovate's harmon-devkit
      rule is kept only as a passive stale-pin signal: it is Dependency
      Dashboard-gated, so it never opens a pin PR unattended. **Leave it
      unapproved while the sync workflow is healthy** — approving it opens a
      second, ref-only PR for a bump the automation is already handling, and
      Renovate cannot do the re-sync, so that PR fails `verify:skills` until
      someone finishes it by hand.
- [ ] **[human-only]** Probe: Read the workspace file and inspect its folder list and VS Code color. Write: none. <!-- reconcile-id: root-verify-harmon-init-code-workspace-op-004 --> Verify `harmon-init.code-workspace` opens the repo's folder in VS Code and has a unique VS Code Workspace color. Then add any other related repos (e.g. other org repos) to the `folders` list in the workspace file so you have quick access to those repos
- [ ] **[human-only]** Probe: Read .gitignore and compare entries with the chosen project stack. Write: none. <!-- reconcile-id: root-extend-gitignore-for-your-stack-the-005 --> Extend `.gitignore` for your stack — the template ships a base; add stack-specific entries via [gitignore.io](https://www.toptal.com/developers/gitignore)
- [ ] **[human-only]** Probe: Inspect the Raycast quicklink list for the workspace target. Write: none. <!-- reconcile-id: root-macos-add-a-raycast-quicklink-alias-006 --> macOS: add a Raycast quicklink/alias that opens the `harmon-init.code-workspace`
- [ ] **[human-only]** Probe: Read the Bunch launcher and its installed symlink in the configured location. Write: `task util:bunch-add`. <!-- reconcile-id: root-macos-bunch-scaffold-the-launcher-wi-007 --> macOS (Bunch): scaffold the launcher with `task util:bunch-add` (if not generated at copier time), then `task util:bunch-install` to move it to iCloud and leave a `.meta/*.bunch` symlink (re-run install if missing)

### Package-manager major upgrades

Before approving a pnpm, npm, or yarn major in Renovate, read its migration
guide. Approval creates the Renovate branch and PR; on that branch, update the
`packageManager` declaration and any Corepack/bootstrap or CI setup together,
regenerate the lockfile with that major, then run `task verify` before merging.
If this repository intentionally remains on an older major, add a local
Renovate package rule that disables only that package-manager update and state
the compatibility reason in the rule's `description`.

## 2. GitHub repo settings

<!-- reconcile-id: root-automated-settings-run-task-setup-gi-008 -->

**Automated settings** — run `task setup:github` (idempotent, safe to
re-run): sets `delete_branch_on_merge: true`, `allow_update_branch: true`,
and `allow_auto_merge: false`, verifies those settings, and enables **Dependabot alerts** and **private vulnerability
reporting** when public. Routing uses `CI_RUNS_ON`, `BROWSER_RUNS_ON`,
`IMAGE_BUILD_RUNS_ON`, `MULTICORE_RUNS_ON` and `ISOLATED_RUNS_ON`. Public
repositories always create or replace all five repository overrides as
`"ubuntu-latest"`, even without flags, so inherited persistent runners
cannot reach jobs.
On private/internal repositories, the script creates missing values only
with `--ci-runs-on`, `--browser-runs-on`, `--multicore-runs-on`,
`--image-build-runs-on` or `--isolated-runs-on`; intentional replacement
also requires the matching `--replace-*` flag. `task setup:github`
supplies the rendered CI answer; pass other class flags after `--`,
for example `task setup:github -- --browser-runs-on '"ubuntu-latest"'`.
Repository values shadow organization values. Isolated selectors may be
strings, label arrays, or objects with usable `labels`; `self-hosted` is
refused case-insensitively, and unsupported shapes fail closed. Requested
invalid isolated values fail before any GitHub access or writes. Repair
an existing unsafe repository value with a safe `--isolated-runs-on` plus
`--replace-isolated-runs-on` (public repositories repair unsafe and
unsupported values automatically before organization checks). Private/internal unsupported shapes fail
closed. Unsafe or unsupported organization values fail only when inherited,
with no repository isolated override. A safe repository value or an explicit
safe isolated value plus replace flag shadows them and succeeds with a
warning. Otherwise ask the organization's routing owner (whoever manages
organization Actions variables) to repair them, or create a safe override.
Unreadable organization values report unknown without failing setup; `task status:setup` reports known violations. Do not add
`dependabot.yml`: Renovate owns routine and vulnerability-remediation PRs;
Dependabot owns advisory alerts.

- [ ] **[human-only]** Probe: Read the live repository rulesets and required checks through the GitHub API. Write: none. <!-- reconcile-id: root-import-the-branch-ruleset-see-archit-009 --> Import the branch ruleset (see [architecture/branch-protection.md](architecture/branch-protection.md)) — do this once `build.yml` and `devcontainer-build.yml` are on `main`, together with `remote-bootstrap.yml`, so the required `verify`/`security`/`devcontainer-verify`/`remote-bootstrap-verify` checks resolve. Merge first, let the `remote-bootstrap-verify` aggregate report on `main`, then import or edit the ruleset. **Use the UI import:** Settings → Rules → Rulesets → **New ruleset ▸ Import a ruleset** → select `.github/Branch Protection Ruleset - Protect Main.json`. (Prefer the UI over `gh api … rulesets`: the API `POST` is not idempotent — re-running creates a duplicate ruleset — and currently rejects the `merge_queue` rule. Check the imported ruleset for rules GitHub omitted as unavailable. To later change the ruleset, edit the existing one in the UI rather than re-importing.) **Import it before provisioning the bot and agent PATs below:** those postures carry no local merge guard ([decision](decisions/2026-10-07-bot-and-agent-postures-carry-no-merge-guards.md)), so this ruleset's code-owner approval and required checks are the only thing between their PAT and an unreviewed merge into `main`.
- [ ] **[human-only]** Probe: Read the existing token coverage and the latest authenticated GitHub workflow result without exposing token values. Write: none. <!-- reconcile-id: root-bot-pat-the-agent-s-gh-token-if-a-fi-010 --> **Bot PAT** — the agent's `GH_TOKEN`. If a fine-grained PAT already covers
      `evanharmon1`, just add this repo to its **selected repositories**; a token is
      scoped to one resource owner, so a **new owner needs a new PAT**. Both layers
      are required — the collaborator grant sets the ceiling, the PAT's repo list
      reaches it. Procedure: [guides/bot-account.md](guides/bot-account.md).
- [ ] **[human-only]** Probe: Read the existing token coverage and the latest authenticated GitHub workflow result without exposing token values. Write: none. <!-- reconcile-id: root-agent-pat-only-if-this-repo-allows-u-011 --> **Agent PAT** — only if this repo allows unattended remote
      lanes (the agent devcontainer, `.devcontainer/agent/`). A **separate**
      fine-grained PAT on the bot account, same permissions as the bot's, expiry
      of 180 days at most, its own repository list, one per resource owner;
      supplied as `AGENT_GH_TOKEN`, never as `GH_TOKEN`. Procedure:
      [guides/bot-account.md](guides/bot-account.md#the-agent-pat-the-agent-postures-own-token).
- [ ] **[human-only]** Probe: Read the configured Sprites posture and current provider account status. Write: none. <!-- reconcile-id: root-fly-io-sprites-paid-opt-in-only-if-t-012 --> **Fly.io Sprites (paid, opt-in)** — only if this repo runs
      remote agent lanes on Sprites (`use_fly_sprites`). A Fly.io organization
      with a credit card on file (new organizations get a one-time trial
      credit; a Sprite is billed for compute while running and for storage
      while idle), and a Sprites API token for that organization kept in your
      secret store — the `sprite` CLI and `sprites/network-policy.sh apply`
      read it, nothing commits it. Then, once per Sprite, the maintainer signs
      its Codex CLI in by hand through `sprite console`; an agent never does,
      and that login is never copied to another machine. Procedure:
      [guides/sprites.md](guides/sprites.md).
- [ ] **[agent-apply-with-fleet-approval]** Probe: Read the live branch ruleset's required checks through the GitHub API and compare them with the checked-in ruleset. Write: `task setup:ruleset`. <!-- reconcile-id: root-add-closing-keywords-to-the-live-bra-013 --> **Add `closing-keywords` to the live branch ruleset** —
      **required, not optional, and no longer deferrable.** Until
      harmon-init#1328 the guard was enforced *transitively*: the job sat in
      `build.yml` and fed the aggregate `verify` check, so a failing guard
      failed a check the ruleset already required. Splitting it into
      `closing-keywords.yml` (so it can keep the `pull_request.edited` trigger
      the build matrix must not have) removes that path — `needs:` cannot cross
      workflows. A live ruleset that does not name `closing-keywords` therefore
      enforces nothing, and a `copier update` cannot fix that for you, because
      it does not mutate live rulesets. After every newly required job has
      reported once, preview with **`task setup:ruleset -- --dry-run`**, then
      run **`task setup:ruleset`** and confirm the additions. It updates the
      existing ruleset via `PUT`, preserving live conditions, bypass actors
      and other rules. It only adds missing contexts: extra live checks stay,
      and integration mismatches need a manual edit and exit non-zero even
      when additions were applied. Non-interactive writes require `--yes`:
      a fleet standardization parent holding the release's fleet approval
      runs the catalog write as `task setup:ruleset -- --yes` (it appends
      `-- --yes` to the catalog `write_task`), then re-probes with
      `task audit:github`. That form still refuses when the named ruleset
      is not live exactly once: the import stays the human-only item above.
      Do **not** re-import the JSON: that creates a duplicate ruleset.
      `task audit:ruleset` confirms the result and reports other policy drift.
      If the API rejects a rule (for example `merge_queue`), add the checks
      to the existing ruleset in Settings → Rules → Rulesets instead.
- [ ] **[human-only]** Probe: Read the live branch ruleset approval conditions through the GitHub API. Write: none. <!-- reconcile-id: root-enable-unattributed-changes-approval-014 --> **Enable unattributed-changes approval in the live branch
      ruleset** — when the checked-in ruleset gains this setting, edit the
      existing main-branch ruleset in Settings → Rules → Rulesets and enable the
      matching additional-approval setting. Do not re-import the JSON: GitHub
      creates a duplicate ruleset rather than updating the live one.

<!-- reconcile-id: root-install-and-activate-renovate-instal-015 -->

**Install and activate Renovate** — install the
[Renovate app](https://github.com/apps/renovate) for **Only select
repositories** and select this repo. In the Mend Developer Portal choose
the **Renovate** product and **Scan and Alert** mode. Do not choose **Scan
Only**: it puts Renovate in silent mode, which scans without creating
checks, issues (including the Dependency Dashboard), or update/remediation
PRs. This repo already has `renovate.json`; keep that configuration rather
than replacing it with a generic onboarding config.

- [x] **[human-only]** Probe: Read the repository app installation and review settings in the GitHub and CodeRabbit interfaces. Write: none. <!-- reconcile-id: root-install-the-coderabbit-app-https-git-016 --> Install the [CodeRabbit app](https://github.com/apps/coderabbitai) on the repo
      (`.coderabbit.yaml` turns automatic reviews off; the dev loop requests them with
      `@coderabbitai review`). Confirm the organization's **Automatic Review**
      setting in the CodeRabbit UI is off as well: CodeRabbit falls back to it when
      the file is missing, and a setting left on reviews every push.
- [ ] **[human-only]** Probe: Read the repository app installation and review settings in the GitHub and Greptile interfaces. Write: none. <!-- reconcile-id: root-install-the-greptile-app-https-githu-017 --> Install the [Greptile app](https://github.com/apps/greptile-apps) on the repo
      (`.greptile/config.json` turns automatic reviews off; the dev loop requests them)
- [ ] **[human-only]** Probe: Read the repository connection and review preferences in Codex settings. Write: none. <!-- reconcile-id: root-connect-codex-cloud-review-connect-t-018 --> **Connect Codex cloud review** — connect this repository in
      ChatGPT Codex settings, grant private-repository access if applicable,
      and confirm review activity is authored by GitHub actor ID `199175422`
      (`chatgpt-codex-connector[bot]`, type `Bot`).
- [ ] **[human-only]** Probe: Read personal Auto review and repository review trigger preferences in Codex settings. Write: none. <!-- reconcile-id: root-disable-codex-automatic-reviews-turn-019 --> **Disable Codex Automatic reviews** — turn **personal Auto
      review** off and set this repository's **Auto code review** preference to
      **Follow personal** — and its review **Trigger** to Follow personal too,
      since an "On every push" trigger sits dormant while Auto review is off
      and arms across every Follow-personal repo at once the moment the
      personal toggle changes. The draft-workbench lifecycle drives Codex with
      explicit `@codex review` requests while the PR is draft; left on,
      `gh pr ready` starts a *new* asynchronous review after the readiness gate,
      and non-draft stops truthfully meaning "ready for a human". Ticking this
      item records that all three knobs are set; once recorded it is settled
      configuration — nothing in the lifecycle gates on it — and the one thing
      worth reporting later is an unsolicited Codex review, the signature of
      the knobs drifting back on.
- [ ] **[human-only]** Probe: Read each connected review service configuration and its draft review setting. Write: none. <!-- reconcile-id: root-any-other-automatic-reviewer-must-re-020 --> **Any other automatic reviewer must review drafts** — if you
      enable one (GitHub Copilot code review, for example — foreman trusts its
      findings via `trusted_actors`), turn on its draft-review option.
      A reviewer that skips drafts first reports *after* promotion, so the
      readiness gate would hand a human a PR it had not actually reviewed.
      Leave it off rather than run it blind to the workbench.

<!-- reconcile-id: root-actions-secret-claude-code-oauth-tok-021 -->

Actions secret: `CLAUDE_CODE_OAUTH_TOKEN` (claude-* workflows) — generate
with `claude setup-token`; the value must start **`sk-ant-oat01-`** (an OAuth
token, billed to your Claude subscription), **not** `sk-ant-api03-` (a raw API
key, billed at pay-as-you-go API rates). Then `gh secret set CLAUDE_CODE_OAUTH_TOKEN`

- [ ] **[human-only]** Probe: Read Foreman configuration and the names of its credential references without revealing credentials. Write: none. <!-- reconcile-id: root-foreman-operator-setup-provision-the-022 --> **Foreman operator setup** — provision the separate READ-ONLY PAT that
      foreman hands to dispatched agents: export/store it as
      `FOREMAN_AGENT_GH_TOKEN` where the bot devcontainer's `init-env.sh` can
      inject it (1Password → devcontainer.env). Run `task setup:github-labels`
      so the `foreman:*` arming labels exist. Import the two tag rulesets
      (`.github/Tag Protection Ruleset - Version Tag Creation.json` /
      `… Immutability.json`, same UI import as the branch ruleset). At
      generation, set `ci_app_integration_id` to the CI GitHub App's numeric
      App ID (the Integration ID used by the ruleset). Find it under the
      account that owns the App: Settings → Developer settings → GitHub Apps →
      your App; use **App ID**, not the client ID or installation ID. If you
      leave it empty, release-please cannot create version tags after importing
      the ruleset; add the Integration actor manually or regenerate with the
      answer set, or update an existing checkout with
      `copier update --trust --data ci_app_integration_id=<id>`. The bypass
      applies to every workflow that mints a token from this App, including the
      Claude implement job's agent push token, so an opted-in repository lets
      that job create `v*` tags, which Version Tag Immutability then makes
      undeletable. Recommend a dedicated release-only GitHub App when that
      matters. The
      Creation ruleset grants it `always` bypass; Immutability keeps an
      empty bypass list on purpose: a moved `v*` tag is code execution in
      every consumer, so nobody bypasses it. Create the standing probe tag on
      an **orphan commit**, so it is reachable from no branch:
      `git tag v0.0.0-probe "$(git commit-tree "$(git hash-object -t tree /dev/null)" -m 'foreman tag-immutability probe target (orphan; keep unreachable from any branch)')" && git push origin v0.0.0-probe`.
      Do not tag `HEAD` or any commit on `main`: `git describe` considers only
      tags reachable from `HEAD` and prefers the nearest, so a probe tag on a
      release commit outranks the release tag and poisons every `git
      describe`-derived version — in a repo that renders itself with Copier
      that fails the template's PEP 440 version check on every commit below the
      tag, locally and in PR CI alike. The probe only needs the remote tag's
      sha to differ from `main`'s, so an orphan target satisfies it
      permanently, and `task test:tag-hygiene` guards the invariant. Preflight
      empirically asserts `v*` tags are immutable and fails until both
      rulesets and the tag exist. Then `task foreman:preflight` (inside the
      bot devcontainer — foreman refuses to start anywhere else) to assert
      the security controls before any dispatch.
- [ ] **[human-only]** Probe: Read .foreman.toml reviewer settings and the latest reviewer gate evidence. Write: none. <!-- reconcile-id: root-foreman-reviewer-gate-check-foreman-023 --> **Foreman reviewer-gate check** — `.foreman.toml`'s
      `[reviewer]` table is foreman's current-head review gate for the PRs it
      shepherds. Before the first dispatch (and again after any Foreman bump),
      confirm the configured `login` still matches the live Codex connector
      identity (actor ID `199175422`), that its terminal results — an APPROVED
      review at the head, or a 👍 from that login on foreman's own request
      comment — still mean what the readiness gate assumes, and that required
      checks run on draft PRs (foreman promotes only after they conclude).
- [ ] **[unknown-when-unprivileged]** Probe: Read the Semgrep workflow and the repository code scanning configuration. Write: none. <!-- reconcile-id: root-free-sast-coverage-harmon-init-has-n-024 --> **Free SAST coverage** — Harmon Init has no CodeQL workflow (its
      first-party source is shell/config; foreman is a pinned external CLI), so
      Semgrep CE runs in `build.yml` at both visibilities. Generated supported
      public stacks run CodeQL automatically (with GitHub's CodeQL Default setup
      turned off via Settings → Advanced Security → CodeQL analysis or
      `gh api --method PATCH repos/OWNER/REPO/code-scanning/default-setup -f state=not-configured`,
      because GitHub refuses advanced uploads while Default setup is on, and if
      Default setup disabled the workflow, then re-enable the CodeQL workflow via
      Actions → CodeQL → "Enable workflow" or `gh workflow enable codeql.yml`);
      free private repos use Semgrep CE unless paid private CodeQL is explicitly
      enabled.
- [ ] **[unknown-when-unprivileged]** Probe: Read the Snyk workflow schedule and configured secret names. Write: none. <!-- reconcile-id: root-choose-the-snyk-posture-harmon-init-025 --> **Choose the Snyk posture** — Harmon Init runs the free baseline
      (Semgrep CE + Dependabot alerts/Renovate + gitleaks) and adds Snyk as an
      advisory second opinion at `snyk_scan_schedule=weekly`. Free private repos
      keep Snyk manual/local via `task security:sast:snyk` and
      `task security:sca:snyk`; local tests consume the same Snyk Organization
      quota. Do not install the Snyk GitHub App for this posture; its PR checks
      are not required by the branch ruleset.
- [ ] **[human-only]** Probe: Read Actions secret names with gh secret list and inspect the Snyk workflow schedule. Write: none. <!-- reconcile-id: root-activate-scheduled-snyk-weekly-set-t-026 --> **Activate scheduled Snyk (weekly)** — set the Actions secret `SNYK_TOKEN`
      (the value must be piped on stdin, e.g.
      `op read "op://<vault>/<item>/<field>" | task secret:set:gh NAME=SNYK_TOKEN REPO=evanharmon1/harmon-init`)
      and run
      `snyk-scheduled.yml` once with **Run workflow**. It runs SAST + SCA only on
      its schedule/manual dispatch—never on PR or push—and remains advisory, so
      it is never added to the branch ruleset. Confirm Snyk recognizes the public
      Git remote and does not debit private-test usage; if it does, run
      `snyk monitor` once and set the Project's Git remote URL in Snyk. A repo
      generated from this template chooses `weekly` (conservative) or `daily`
      (public or accepted unlimited OSS); prefer weekly for any deliberately
      budgeted private repo and check Organization Usage before enabling it.
- [ ] **[human-only]** Probe: Read Actions secret names with gh secret list and inspect the latest log of the failed-runs report. Write: none. <!-- reconcile-id: root-set-up-notifications-telegram-050 --> **Set up notifications (Telegram)** — create the bot, then store
      `TELEGRAM_BOT_TOKEN` and `TELEGRAM_CHAT_ID` as Actions secrets, the values on
      stdin. Then send the test message: Actions → **Report Failed Runs** → **Run
      workflow**. It warns when a secret is missing. A report warns only when it has
      a message to send. The steps are in [guides/notifications.md](guides/notifications.md).
- [ ] **[human-only]** Probe: Read GitHub App registrations for the expected CI app name. Write: none. <!-- reconcile-id: root-create-the-ci-github-app-evanharmon1-027 --> **Create** the CI GitHub App `evanharmon1-ci` by hand (one App per org;
      **Settings → Developer settings → GitHub Apps**), or reuse the org's existing one.
- [ ] **[human-only]** Probe: Read the CI GitHub App permissions in its settings. Write: none. <!-- reconcile-id: root-confirm-ci-github-app-permissions-th-028 --> **Confirm CI GitHub App permissions** — the App must grant
      **Checks: Read-only**, **Commit statuses: Read-only**, and
      **Actions: Read-only** for
      claude-implement's `gh pr checks`. For an existing App, update its
      **Permissions & events** and accept the new permissions on **every
      installation**; until then, `create-github-app-token` fails and
      claude-implement cannot start. See
      [architecture/security.md](architecture/security.md#ci-automation-identity-github-app).

<!-- reconcile-id: root-install-the-app-on-this-repo-install-029 -->

**Install** the App on this repo — **Install App → Only select repositories**
(the harmon-init repos that run release-please / claude-* / project-automation),
**not "All"**. **Creating the App is not enough:** an App whose credentials are
set but which is *not installed* on the repo makes
`actions/create-github-app-token` fail at runtime with a **404**
(`Not Found` — "not installed on this repository"). This is the single
easiest step to miss.

<!-- reconcile-id: root-set-ci-app-client-id-actions-variabl-030 -->

Set `CI_APP_CLIENT_ID` (Actions **variable**) + `CI_APP_PRIVATE_KEY` (Actions
**secret**) — **pipe the `.pem` in** (never paste it; flattened newlines break
the key), and **scope both to those same repos** (least privilege — the key can
act as the App: commits, PRs, releases, workflow edits):

```bash
gh secret set CI_APP_PRIVATE_KEY --org evanharmon1 \
  --visibility selected --repos <repo-a>,<repo-b> < evanharmon1-ci.private-key.pem
gh variable set CI_APP_CLIENT_ID --org evanharmon1 \
  --visibility selected --repos <repo-a>,<repo-b> --body "<client-id>"  # Iv…-style, not the numeric App ID
```

Personal account: use `--repo evanharmon1/harmon-init` instead of
`--org`/`--visibility`/`--repos`. Re-running `--repos` **replaces** the list —
re-run with the full list to add a repo. Drives release-please, the claude-*
workflows, and project-automation; blast-radius + rotation in
[architecture/security.md](architecture/security.md).

- [ ] **[human-only]** Probe: Read package publishing permissions and the current package list. Write: none. <!-- reconcile-id: root-ghcr-ensure-the-org-user-allows-publ-031 --> GHCR: ensure the org/user allows publishing packages; the first
      devcontainer prebuild populates `ghcr.io/evanharmon1/harmon-init-devcontainer` on merge to main

<!-- reconcile-id: root-github-project-run-task-setup-github-032 -->

GitHub Project: run `task setup:github-project` (needs
`gh auth refresh -s project`) to create the owner's default project (titled
`evanharmon1 Project`) and idempotently sync its `Status` pipeline — see
[project-management.md](project-management.md).
On a personal account it also creates Product as a project field (issue
fields are org-only; there is deliberately no Priority, Size, Domain, or
Layer field — see project-management.md, "Fields" and "Label or
field?"); status automation is a separate follow-up — the board is set
up, but issue/PR status isn't auto-synced yet. Re-runs **append** any
starter option the Status field is missing (so a value added by a later
harmon-init release lands on the next run) and never touch, reorder, or
delete the options you added.

- [ ] **[human-only]** Probe: Read the project field list and compare it with the documented migration state. Write: none. <!-- reconcile-id: root-upgrading-from-a-release-before-875-033 --> **Upgrading from a release before #875?** If this repo's board still
      carries `Domain`/`Layer` fields from an earlier harmon-init release, they
      are not deleted automatically — retiring them is a deliberate,
      irreversible operator step. See
      [project-management.md](project-management.md), "Migrating a board that
      still has one."
- [ ] **[human-only]** Probe: Read the project field list for Priority and Size. Write: none. <!-- reconcile-id: root-delete-the-priority-and-size-project-034 --> **Delete the `Priority` and `Size` project fields on an
      existing board** — only if this repo's board was set up by a release
      before harmon-init#1451; they are not deleted automatically, and
      deleting a field destroys every value on it, unrecoverably. Do it after
      the classification labels exist (on a personal account,
      `task setup:github-labels` provisions the `priority:*` labels that
      replace `Priority`, plus `priority-ai:*` for the AI's separate
      suggestion beside it) and
      after enumerating every board and view that references each field
      (harmon-init#910), as [project-management.md](project-management.md),
      "Migrating a board that still has one" (the Priority / Size entry) lays
      out. On a personal account both fields go; on an organization only `Size`
      was ever a project field — its `Priority` is GitHub's built-in issue
      field and stays.
- [ ] **[human-only]** Probe: Read the project field configuration and compare it with the documented migration state. Write: none. <!-- reconcile-id: root-upgrading-from-a-release-before-harm-035 --> **Upgrading from a release before harmon-init#1047
      (`method:*` → `strategy:*`)?** Run `task setup:github-labels` first so
      the `strategy:*` destinations exist, then use the read-only report and
      guarded maintenance flow below. For each live value among `oneshot`,
      `plan`, `plan-approved`, `orchestrate`, `council`, and `human-led`, pass
      one `--migrate method:<v>=strategy:<v>`; the guarded flow attempts to move
      associations for matching issues, PRs, and discussions found in its paginated snapshots,
      re-reads them, and only then allows `--prune` to remove zero-association
      retired labels.

<!-- reconcile-id: root-labels-run-task-setup-github-labels-036 -->

Labels: run `task setup:github-labels` to seed this repo's starter label
families from `label-registry.json` (see the generated taxonomy table in
[project-management.md](project-management.md)) — grow `domain:` values
there as the product's own problem-space vocabulary and `area:` values as
its solution-space subsystems; both starter lists are a floor. `layer:`
is product-independent and normally needs no edits. Labels are per-repo,
so run it in each repo; org default labels (org Settings → Repository,
UI-only) only seed new repos.

- [ ] **[human-only]** Probe: Read issue Tier labels and the tier pin labels before classification. Write: none. <!-- reconcile-id: root-pin-any-hand-applied-tier-before-the-037 --> **Pin any hand-applied Tier before the first classification
      write** — on an existing repository an unqualified `tier:<value>` label
      used to be a human's implementer override; it is now the cache automation
      rewrites. On an unpinned issue with Risk and Complexity set, a writer of
      those axes (such as the triage skill, once its pin carries
      harmon-devkit#1250) adds the derived Tier and removes every other tier
      label.
      The classification reconciler does the same on its schedule (daily on a
      personal-account repository, monthly on an organization one).
      Before that first write, add `tier:pinned` to each open issue whose
      hand-set tier label you want to keep.

<!-- reconcile-id: root-after-a-copier-update-that-adds-labe-038 -->

**After a `copier update` that adds label families** (e.g. `impact:*` — a
pure addition), re-run `task setup:github-labels` to provision the new
labels here — it is additive and never deletes, so existing labels and
the issues they sit on are untouched — then classify open issues with the
added families. A RENAMED label is not a pure addition — rename it in
place first; where both names already exist, migrate the old associations
before retiring the old label. Where an entry here gives its own steps, as
for `method:*` → `strategy:*` above, follow those.

- [ ] **[human-only]** Probe: Read the repository label list and its issue usage before considering retirement. Write: none. <!-- reconcile-id: root-inspect-live-label-drift-before-reti-039 --> **Inspect live label drift before retiring anything** — keep
      the default setup path additive, then run
      `./scripts/setup-github-labels.sh --repo <owner/repo> --report-unregistered`
      with the same `--foreman` / `--release-please` profile flags used for
      setup when you want to mirror provisioning. Maintenance protection still
      includes every non-retired registered family, including gated tool labels,
      when those flags are omitted. This is read-only: it pages through the
      live labels, all-state issues and pull requests, and repository
      discussions, and reports separate association counts. An indeterminate read is a stop, not
      permission to clean up.

<!-- reconcile-id: root-retire-any-legacy-agent-claim-labels-040 -->

**Retire any legacy `agent:*` claim labels or pre-2026
`codex`/`copilot` labels** — use the guarded maintenance flow, never a
direct `gh label delete` or a hand-written association list. Perform its
write path in a quiescent maintenance window: pause claim/release,
Foreman, release-please, and other human/API label writers for the whole
run. `--report-unregistered` is read-only, but its counts are a snapshot;
run it again immediately before `--prune`.

`suggest:*` (superseded by the derived Tier) and `tier:adaptive` (no rung
on the Tier scale) have no `--migrate` destination, and the command
refuses one: remove the label from every issue, pull request and
discussion that carries it (an issue then resolves through its derived
Tier), then run `--prune`.

For fixed-family sources, these mappings are authoritative:
`agent:claude-code` → `claim:claude`, `agent:codex` → `claim:gpt`,
`agent:gemini-cli` → `claim:gemini`, `agent:kimi-k2` → `claim:kimi`, `agent:qwen-code` →
`claim:qwen`, and `claim:codex` → `claim:gpt`. Pass one repeatable
`--migrate OLD=NEW` per exact live
source, together with `--prune`; for example,
`./scripts/setup-github-labels.sh --repo <owner/repo> --prune
--migrate agent:gemini-cli=claim:gemini`. `--migrate` does not match a
prefix, so each live model-level source needs its own mapping. The
`OLD=NEW` form contains exactly one `=`; a label name containing `=` must
be relabeled per record instead of passed to bulk migration. Move only
the family segment for fixed mappings and preserve the recorded model
suffix, e.g. `claim:codex:sol` → `claim:gpt:sol`; model-level labels
refine rather
than replace their family-level label, and the command retains or adds
both associations. If a recognized model-level
destination is absent, the command creates it after confirmation by
copying metadata from the live family label; missing family labels stop
maintenance and require setup first.

Use this association-migration path, not `gh label edit` or a hand-written
create-then-delete sequence: the command validates a live registry
destination or creates a recognized on-demand model destination as
described above, attempts the association move for each matching issue,
PR, and discussion found in its paginated snapshots, then permits
`--prune` only when a fresh snapshot
shows the source has zero associations. Enumerate
model-level names explicitly with `gh label list --repo <owner/repo>
--limit 1000 --json name --jq '.[].name' | grep -E
'^claim:(codex|copilot):'`; for each source, inspect all-state
`gh issue list --label <old> --state all --limit 1000` **and**
`gh pr list --label <old> --state all --limit 1000`. An exactly-full
manual result is capped; increase the limit and rerun before writes. The
maintenance path itself uses `gh api --paginate` and refuses an
indeterminate read.

Copilot is a broker, not a fixed family: `mai` is only the picker default
and is never a guessed destination. Do **not** pass
`agent:github-copilot*` or `claim:copilot*` to bulk
`--migrate` — the command rejects broker-derived sources because one
destination cannot represent mixed runtime records. For `claim:copilot`,
inspect each issue/PR's claim/session record and relabel that record to
`claim:<actual-family>`; use `claim:mai` only when the record confirms
MAI. Apply the same per-record distinction to
`claim:copilot:<model>` and preserve a model
suffix only after the actual family is known. Include Discussions in that
per-record inventory: the read-only report gives their association count,
and the Discussions UI or GraphQL API identifies the records to relabel.
If a live claim's record is
missing, settle it with its owner or leave the label untouched rather
than guess. Add and verify the per-record destination before removing the
old association; after every record is handled, a fresh zero-association
snapshot may permit guarded `--prune` to attempt retiring the source.

Before moving any in-flight `claim:*`/legacy `agent:*` marker, settle the
claim or amend its durable record in the same sitting: its release path
names the exact label it will remove, and moving only the issue/PR
association strands the replacement marker. Interactive runs confirm on
the TTY; automation must state destructive intent again with separate
`--yes` (piped stdin is refused).

The command verifies each migration around source removal, then takes one
complete, bounded post-migration association snapshot before the deletion
batch and fails closed on read/verification errors, but GitHub has no transaction or
compare-and-swap that binds the final read to the following edit/DELETE.
A concurrent writer can still change labels after that read and before
the request, and the command cannot undo a successful concurrent
mutation. If writers were not paused or any verification drifts, treat
the operation as incomplete, reconcile live associations, and rerun in a
new quiet window; do not infer association preservation from a successful
exit alone; this is a guarded best-effort operation at that API boundary.

- [ ] **[human-only]** Probe: none. Write: none. <!-- reconcile-id: root-project-views-create-the-starter-vie-041 --> Project views: create the starter views that the Views section of
      [project-management.md](project-management.md) specifies — including
      Needs review and Human queue — in the Project UI. Projects V2 has no view
      API, so this is a one-time manual step; the filters and layouts are in
      that section.
- [ ] **[human-only]** Probe: none. Write: none. <!-- reconcile-id: root-github-project-auto-add-adds-every-i-042 --> GitHub Project auto-add (**adds every issue to the board**): in the
      Project's **Settings → Workflows**, turn on **"Auto-add to project"** and
      point it at this repo (filter `is:issue`, `is:pr`) so *every* new issue and
      PR lands on the board automatically, however it's created. GitHub's native
      built-in — no Actions or tokens, and it's the reliable way to guarantee
      coverage (the issue-form `projects:` key only covers form-created issues and
      needs a static project number). See
      [project-management.md](project-management.md).

## 3. Framework scaffolding (conventions-only template)

- [ ] **[human-only]** Probe: Read project manifests and Taskfile build and test tasks for the chosen toolchain. Write: none. <!-- reconcile-id: root-add-the-project-s-primary-toolchain-043 --> Add the project's primary toolchain; extend Taskfile `build`/`test` accordingly

## 4. Secrets & environment

- [ ] **[human-only]** Probe: Read local environment references and the configured 1Password environment without exposing secret values. Write: none. <!-- reconcile-id: root-for-local-env-needs-use-1password-en-044 --> For local `.env` needs, use **1Password Environments** (mounts a virtual
      `.env`; secrets never hit disk or git) or `op run`/`op inject`. Commit only
      `.env.example`-style files
- [ ] **[human-only]** Probe: Read the configured secret references and the devcontainer configuration without reading secret values. Write: none. <!-- reconcile-id: root-devcontainer-secrets-create-a-1passw-045 --> Devcontainer secrets: create a **1Password environment** that mounts
      `.devcontainer/devcontainer.env` (and `.devcontainer/dev/devcontainer.env`)
      with `CLAUDE_CODE_OAUTH_TOKEN` and `AGENT_DECK_TELEGRAM_KEY`, plus
      `GH_TOKEN` for the bot profile and `TS_AUTHKEY` for the dev one — the dev
      profile carries no `GH_TOKEN` and runs `gh auth login` instead.
      `init-env.sh` enforces the per-profile
      allow-list; on Coder the values come from workspace parameters. The
      agent posture's `.devcontainer/agent/devcontainer.env` takes only
      `AGENT_GH_TOKEN` and `CLAUDE_CODE_OAUTH_TOKEN` (plus opted-in provider
      keys) and refuses to build with anything else. See
      [guides/devcontainers.md](guides/devcontainers.md)

## 5. Docs & meta

- [ ] **[human-only]** Probe: Read README.md and docs for unresolved TODO markers. Write: none. <!-- reconcile-id: root-fill-in-the-todo-markers-in-readme-m-046 --> Fill in the `TODO:` markers in README.md and docs/ (architecture diagram first)
- [ ] **[human-only]** Probe: Read README badge links and the latest GitHub Actions results. Write: none. <!-- reconcile-id: root-confirm-readme-badges-render-actions-047 --> Confirm README badges render (Actions URLs are correct once CI runs)
- [ ] **[human-only]** Probe: Read the repository release list and release task configuration. Write: `task release:init`. <!-- reconcile-id: root-initial-release-when-ready-task-rele-048 --> Initial release when ready: `task release:init` (v0.1.0) — releases stay manual
- [ ] **[human-only]** Probe: Read the Copier answers commit and compare it with the current harmon-init release. Write: none. <!-- reconcile-id: root-stay-current-with-harmon-init-period-049 --> Stay current with harmon-init: periodically run `copier update --trust` to pull
      template improvements (a three-way merge — your own edits are preserved). The
      standardize-repo skill (`update` mode) automates this and verifies the result.
