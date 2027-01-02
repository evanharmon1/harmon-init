# CI/CD

How continuous integration and delivery are wired in Harmon Init. Gate
jobs delegate to Taskfile targets, so local hooks, CI, and humans run identical
commands. Change-detection plumbing (`changes`, `devcontainer-changes`)
and the `verify` aggregates call scripts directly, passing event SHAs where
applicable.

## Quality gate

The pipeline runs `check → build → validate → test → security` (see
[../conventions.md](../conventions.md)). `build.yml` runs these as parallel jobs
plus an aggregate **`verify`** job; branch protection requires `verify` +
`security` to pass before a PR can merge to `main`.

For Astro sites, `build-test` runs `task validate:links:external` on built
HTML after Validate and Test. It also runs last in `task ci`, so a third-party
outage cannot prevent deterministic checks from running. Local `task verify`
and `task validate` check locally resolved links against `dist/` offline.
The offline check skips remote URLs. To allow unpublished canonical URLs,
`lychee.toml` excludes HTTPS links on every port of the exact hostname in
`site_url`. Neither check covers other HTTPS services on that hostname.

## Docs-only pull requests

Build and preview classify only docs-only changes; no other change categories
skip app gates. The contract is:

1. The sole path allowlist is `[gates].docs_only_paths` in `.devflow.toml`.
   `scripts/ci-changes-classify.sh` reads that key without Node; it never
   maintains a second path list. The defaults are `docs/**`, `specs/**` and
   `*.md`: the last glob matches only root Markdown files. App content such as
   `src/pages/about.md` or `src/content/posts/p.md`, nested `terraform/README.md`
   and `.claude/` Markdown select a full run.
2. Classification fails closed: a path outside the allowlist, a rename,
   deletion, symlink or file-mode change, empty diff, missing merge parent,
   unreadable or unsupported allowlist all select a full run. Multiline strings
   or ambiguous policy lines also select a full run. Workflows, `.github/actions/`,
   Taskfile, `scripts/`, `.devflow.toml` and the classifier always select a full
   run, even when an allowlist glob would match them. The classifier
   compares the PR merge ref's first parent (current base tip) with its merge
   result, never the potentially stale event `base.sha`.
3. Pushes to `main`, `merge_group` and manual runs execute every job regardless
   of a docs-only output. The skip predicate applies only to `pull_request`.
4. `verify` accepts a required job's skip only on a PR with a successful
   `changes` job and `docs_only=true`, and only for that job's explicit
   docs-only eligibility. It logs `deliberately skipped: docs-only` per job;
   a skip caused by an upstream failure fails the aggregate. Existing fork
   suppression is verified separately inline, without checking out fork code.
5. `task test:ci-changes-classify` belongs to `test:suite`, so repository guards
   and local `verify` exercise the classifier even on docs-only changes.
6. `security` and its `security:secrets` scan never skip for docs-only changes.
   `check` and `repo-guards` also continue to run.

On docs-only PRs, `build-test`, `e2e`, `a11y`, `lighthouse`, `render-parity`,
`codegen-guard`, `devcontainer-permissions` and the preview `deploy` job skip
where those jobs exist. The existing non-blocking status of `a11y` is unchanged.
The root-only `template-test` matrix always runs, including on shipped Markdown
under `template/`. Local `task verify` still runs its full gate; classification changes CI job
scheduling only.

## Workflows

- `build.yml` — on push/PR to `main`: changes, check, repo-guards, devcontainer-permissions, security, template-test, then the
  aggregate **`verify`** job.
  It also runs for pull requests into, and pushes to, `batch/**`; those runs
  report the aggregate as **`verify-batch`** instead of `verify`. See "Batch
  branches in CI" in [devflow.md](../guides/devflow.md).
  Its `pull_request:` trigger is
  `[opened, synchronize, reopened]` — **no `draft` filter**, so it fires on
  draft PRs too. That is load-bearing, not incidental: PRs are drafts for their
  whole automated life (AGENTS.md, "Dev Loop"), and the readiness gate that
  promotes one reads these check results. Gating a job on
  `github.event.pull_request.draft` would leave the gate with nothing to read
  until after the handoff it is supposed to authorize.
  **`edited` is deliberately absent** (#1328): it fires on a title/body edit,
  and the readiness gate *requires* body edits to tick `## Deferred findings`
  — so carrying it here made settling a finding restart the checks, security and all
  seven template-test profiles, putting condition 1 (checks concluded) back to
  pending at the last step before promotion. `edited` also covers a
  base-**branch** change; losing that re-run is accepted, because retargeting a
  PR is rare and `strict_required_status_checks_policy` forces an up-to-date
  head before merge, which arrives as a `synchronize`.
  **One list, not two**: `repo-guards` runs `task ci:repo-guards`, which
  calls the instruction audit and `test:suite` plus `verify:skills` (network).
  The suite is the Taskfile's one list of `test:*` guards shared with local
  `verify`. `task test:verify-ci-parity` remains a separate workflow step,
  outside the aggregate it guards: it fails if the workflow drops the
  `ci:repo-guards` call, that task drops `test:suite`, or `verify` drops the
  suite or adds a stray `test:*` entry.
  The split runs `check` and repository guards, plus devcontainer permissions in parallel,
  reducing the critical path to the longest job. Each additional job pays a
  setup phase and its own per-minute billing rounding; this can increase
  runner minutes and queueing on a small self-hosted pool. Measure the
  `repo-guards` duration in each repository: its parallel suite includes
  render-based checks here, so the split alone promises no fixed duration.
- `closing-keywords.yml` — the metadata-only gate that refuses a same-repo
  `Closes #N` while `#N` has unchecked task-list items. It lives in its own
  workflow precisely so it can keep `pull_request.edited`: it reads the PR
  title and body, so a body edit genuinely changes its input. `closing-keywords`
  is a required status check in its own right, keyed by the job id — keep that
  id stable. `task guard:closing-keywords` is the local pre-flight
  (`scripts/guard-closing-keywords.sh`). It runs for PRs into `main` and into
  `batch/**`. A lane PR into a batch may reference its unfinished issue with
  `Refs`; if it carries a closing keyword, the issue is checked as usual. A batch
  PR is checked through its title, body and every commit message, because the
  lane commits carry the keywords that close issues when the batch lands.
- `claude-plan` / `claude-implement` / `claude-review` — **mention-only**: an
  explicit `@claude` mention naming `plan`, `implement`, or `review` in a
  comment or review from a sender on the `claude_authorized_members` allowlist. There is no
  label trigger and no open/assign trigger; the retired `claude-plan`,
  `claude-implement`, and `claude-review` labels are gone, because a label or an
  assignment carries no actor the allowlist can check on every path. Each run
  applies `claim:claude` to an unclaimed target once the sender gate passes and
  removes it in an `always()` cleanup step, which covers the failure,
  step-timeout and cancellation paths. On a target that already carries a
  `claim:*` or `agent:*` label, `claude-plan` and `claude-implement` refuse to
  start; `claude-review` only reads and comments, so it runs and leaves that
  label as it is. The cleanup is not a guarantee: a release whose DELETE fails
  leaves the marker in place and turns the job **red** on purpose (a masked
  failure would be permanent, since no later run removes a claim it did not add),
  and runner loss, a force-cancel, or the job cap firing can strand the label
  with no cleanup at all. A stranded `claim:claude` blocks further `plan` and
  `implement` mentions on that target until someone removes it by hand.
  To plan and implement in one run, an authorized sender posts a new **issue**
  comment containing only `@claude` followed by one space and `chain`. PRs and
  reviews cannot start the chain. The plan job posts the final plan as a
  separate issue comment and checks that GitHub returned the same text and a
  comment ID. Only after publication and claim release succeed does the
  implementation workflow take a fresh claim and use that exact plan, even
  if someone later edits the comment. A missing plan, failed post or new
  competing claim stops the chain. Each stage keeps its own budget and
  optional zero-usage retry. Use `plan` alone to inspect the plan first.
  `claude-implement` opens a **draft** PR as its normal deliverable and never
  promotes it: it cannot complete the readiness gate, so the handoff belongs to
  a shepherd session.
- The `build.yml` security job runs gitleaks + dependency audit + Semgrep CE
  (this repo has no CodeQL workflow — no first-party CodeQL-supported
  language). Generated repos with `use_codeql=true` add `codeql.yml`, and
  their security job runs Semgrep CE only when the repository is private
  without the paid CodeQL opt-in.
- `snyk-scheduled.yml` — this repo's **weekly** (Sunday 06:23 UTC) Snyk Code +
  Open Source second-opinion scans. It has only schedule/manual triggers,
  consumes no PR checks, and is not part of branch protection. Generated
  repositories opt into the same workflow explicitly via `snyk_scan_schedule`
  (`weekly` or `daily`). See [security.md](security.md) for quota guidance.
- Generated repos with `include_terraform=true` get `terraform.yml`.
  With `TERRAFORM_CI_ENABLED=true`, reviewers of same-repository PRs get
  one Terraform plan comment. It identifies the base, head and planned
  merge commit. Expand it for value diffs or follow the link to the
  attempt that produced the plan if the preview was truncated.
  The workflow checks both revisions just before publishing. Either can
  move afterward, and a base push alone does not refresh the comment.
  Before approving, compare both SHAs with the live PR and require a
  passing `terraform-verify` for the current revision. If stale, update
  the PR branch and wait for fresh checks. Rerunning an old workflow
  reuses its original revisions.
  If planning fails or a push removes the Terraform changes, the workflow
  replaces any previous preview with a status message. A failed update
  blocks `terraform-verify` even when planning was skipped. Forks and
  merge groups skip publication.
  Only `terraform-plan-comment` has `pull-requests: write`. It receives
  the masked text from `terraform show -no-color`. Mark confidential
  values sensitive in Terraform because unmarked values can appear on the PR.
  A push to `main` creates and applies its own saved plan.
- `devcontainer-build.yml` — prebuilds the devcontainer images to GHCR and
  aggregates into the **required** `devcontainer-verify` status check. Like
  `verify` and `terraform-verify`, it carries **no workflow-level `paths:`
  filter** — a filtered workflow never reports on an unrelated PR, and a
  required check that never reports blocks the merge forever — so a
  `devcontainer-changes` job decides internally whether the expensive `build`
  and `devcontainer-assert-bot` jobs need to run, and a docs-only PR gets a
  passing `devcontainer-verify` without either one building. Its
  `devcontainer-assert-bot` job starts a real bot container
  (`scripts/devcontainer-smoke.sh`, sharing the build job's registry cache)
  and runs `bot-autonomy.sh verify` inside it via `docker exec`, so the
  fail-closed, non-interactive policy every installed harness is supposed to
  run under (see [security.md](security.md)) is checked against the built
  image, not just its source files. This container-assertion step is a
  **CI-only** check, deliberately absent from the local `task ci` mirror:
  `scripts/devcontainer-smoke.sh` has no graceful skip (it falls back to `npx
  @devcontainers/cli` rather than a no-op when the CLI is absent, fails hard
  without a reachable Docker daemon, and refuses outright from a linked git
  worktree — a real gap for this repository's own `task worktree:new`-based
  workflow). `task test:devcontainer:root` remains the separate, manually
  invoked local equivalent. #1137's fail-closed guarantee is independently
  satisfied by `apply`/`verify` failing container creation or start directly,
  regardless of any CI signal; this job is a second, PR-visible one on top,
  now a required one. A fork pull request touching `.devcontainer/**` still
  passes `devcontainer-verify` vacuously (every repository-controlled job is
  skipped at the fork trust boundary). `merge_group` builds run in a
  dedicated `build-merge-group` job whose own `permissions:` grant no
  `packages` scope at all, bounding what unreviewed devcontainer content
  can do (the actual enforcement is `require_code_owner_review`, which
  covers this workflow file too — see branch-protection.md), and jobs that
  run on `merge_group` are pinned to a GitHub-hosted runner regardless of
  `CI_RUNS_ON`. `devcontainer-assert-bot` stands down entirely there
  instead, because its registry cache cannot go credential-free per event —
  see [branch-protection.md](branch-protection.md) for the fork-PR trusted-rerun
  runbook and the merge_group carve-out.
- `publish-harmon-devcontainer.yml` — **root-only**: validates and publishes the
  shared amd64/arm64 toolchain image, then maintains its reviewed pin PR.
- `claim-release.yml` — on `issues closed`, on `pull_request closed` **unmerged**,
  and on `pull_request` **merged into the default branch** (releasing the
  branch-bound claim of a partial `Refs` PR whose issue correctly stays open,
  via `scripts/claim-release-merged.sh`),
  releases the claim markers a session left on an issue. It holds `issues: write`
  and parses attacker-writable comment bodies, so it always checks out the
  **default branch** and never a PR head. It only wires events to
  `release-claim.sh` in the vendored `track-work` skill, and no-ops with a
  notice when that script is absent. The template gates it on
  `claim_release_available` — `use_skills_sync` alone, deliberately **not** on
  the `universal` category that carries the script, because categories are
  edited in `.skills-sync.yaml` without updating any copier answer and a
  narrower gate would never re-render for a repo that added them (#622).
- `classification-reconcile.yml` / `classification-event.yml` — keep each open
  issue's derived Tier and `needs-triage` current: a schedule plus a per-issue
  job for human edits (see [Issue classification reconciler](#issue-classification-reconciler)).
- `report-failed-runs.yml` — tells the maintainer when a run nobody watches
  fails (see [Failed-run report](#failed-run-report)).
- `release.yml` — release-please maintains the rolling release PR.
- `release-content-guard.yml` — fails a PR into `main` or `batch/**` that would
  land release-worthy content under a commit subject that cuts no release. A
  PR is judged by its title. A batch PR (a same-repository `batch/**` head into
  the default branch) lands by rebase merge, so each of its commits is also judged
  by its own subject against the paths that commit changes. See
  [conventions.md](../conventions.md#releases).
- `close-milestone-on-release.yml` — closes the milestone matching the tag on release publish.
- `update-shfmt.yml` prepares and verifies [shfmt migrations](#shfmt-migrations)
  before a separate job publishes a draft PR.
- `update-node.yml` prepares [signed Node updates](remote-environments.md#signed-node-updates) for the shared image and remote bootstrap in a draft PR.
- `sync-harmon-devkit.yml` — **root-only**: turns a published harmon-devkit
  release into a verified pin-and-sync PR (see below).
- `remote-bootstrap.yml` — **root-only**: proves
  `images/devcontainer/bootstrap-remote.sh` on a stock `ubuntu:24.04` container.
  The **required** `remote-bootstrap-verify` aggregate reports on every PR,
  main push, merge-group and manual event with `if: always()` and no workflow
  path filter. `bootstrap-changes` calls `scripts/remote-bootstrap-changed.sh`,
  which uses the devcontainer detector's fail-safe,
  NUL-delimited, no-rename diff approach to retain the expensive proof's path
  filter internally; unrelated PRs pass a deliberate no-op. Push and manual
  runs reconcile unconditionally. The aggregate requires a successful detector
  and a successful proof when relevant, and fails on missing detection output.
  The pin contract
  (`task test:bootstrap-remote`) runs unconditionally, inside `test:suite`,
  in `build.yml`'s `repo-guards` job and in `verify`, so a change to any input it reads — the install scripts,
  the pins, or the allowlist tables in
  [remote-environments.md](remote-environments.md) it derives its host sets
  from — is checked on every pull request rather than behind a path filter that
  had to be re-derived by hand whenever the guard grew an input. `bootstrap`
  runs the thing: it seeds the two traps a real remote VM
  has (a Python `yq` at `/usr/bin/yq`, a POSIX locale), installs the core and
  agents tiers against a five-minute budget recorded in the job summary, runs
  the bootstrap a second time and requires **zero new installs** and a
  **byte-identical manifest** (no pinned version moved) — apt upgrades are
  reported in the job summary, not gated, because the apt packages are
  unpinned and converge on the archive by design —
  asserts that the agent posture landed (both managed destinations
  byte-identical to `.devcontainer/config/agent/`, and
  `HARMON_BOOTSTRAP_POSTURE_GAPS=0` on the first run),
  after writing architecture and elapsed measurements to the summary so a
  posture or budget failure still leaves them visible,
  asserts that `op`, Homebrew and Tailscale are absent, and then runs
  `task check` in the checkout using only what the bootstrap installed. Its
  detector and container job are fork-gated like the image publisher's, for
  the same reason: the proof executes checked-out shell as root. On a fork PR,
  the aggregate checks both deliberate skips without checking out fork code;
  that passing boundary check provides no posture proof. All merge-group jobs
  use GitHub-hosted runners and read-only contents permission. The proof is a
  CI-only check outside the local `task ci` mirror: it needs a stock Ubuntu
  container, a Docker runner and real downloads. The job runs on the runner's native
  architecture. `IMAGE_BUILD_RUNS_ON`, then `CI_RUNS_ON`, selects its runner
  and architecture, deciding whether arm64 is exercised outside merge groups.
  Only the root ruleset requires this aggregate; consumers ship neither this
  producer workflow nor its required context. The maintainer applies the live
  context after merge and after it reports on main, as
  [branch-protection.md](branch-protection.md#applying-the-ruleset) describes.
  See [remote-environments.md](remote-environments.md).
- `macos-bash-compat.yml` — **root-only**, non-blocking: runs
  `task verify:macos-bash-compat` (`scripts/verify-macos-bash-compat.sh`) on
  `macos-26` on pushes to `main`, `workflow_dispatch`, and pull requests
  touching shell scripts, Taskfiles, workflows, or hooks. It checks that
  `/bin/bash` is Apple Bash `3.2.*`, prepends a `bash` shim targeting
  `/bin/bash` plus a hostile `PATH` entry containing spaces and shell/sed
  metacharacters (with a tripwire that fails closed if `PATH` is ever
  reinterpreted as shell syntax), and runs `task lint:shell`, `task test:suite`,
  `task test:ci-results`, and `task test:agent-profile` against the Darwin
  versions of the lint tools pinned in `.github/actions/setup/action.yml` plus
  `copier`. It skips the heavy `test:template` profile render matrix and stays
  out of `Protect Main`'s required status checks while proving speed and
  stability on `main`. Public `harmon-init` runs GitHub-hosted `macos-26`
  minutes at zero cost so private consumer repositories do not pay macOS runner
  rates to validate template-originated shell scripts.

## Failed-run report

`report-failed-runs.yml` starts after every finished run of a watched workflow
and keeps **one** rolling issue for the repository. The issue mentions a person
and names each failing workflow with its run, commit and failed jobs. A new
issue or a comment appears only when something starts to fail; a repeat updates
the body. When nothing fails any more, the issue closes with a comment. The
logic is `scripts/report-failed-runs.sh`, tested offline by
`task test:report-failed-runs`.

- **Watched:** `build.yml`, `devcontainer-build.yml` and every scheduled
  workflow. The `workflows:` list in the workflow file is the only list; the
  test fails when one of these is missing. Other workflows that run on a push,
  such as `release.yml`, are not watched. Nor is `macos-bash-compat.yml`: it is
  advisory and fails whenever it gets no machine. The default branch must be
  called `main`.
- **Counted:** a push run and a scheduled run (`schedule` or
  `repository_dispatch`) can run different jobs, so each kind fails and recovers
  for itself. `workflow_dispatch`, pull request, merge group and fork runs never
  count. A cancelled or skipped run says nothing, so the result before it stands.
- **Failing until proven otherwise:** only a successful run that is as new as the
  recorded failure, or newer, is a recovery. After a lost event the status is
  right again with the next one, but the message about a recovery in between can
  be missing.
- **By hand:** closing the issue does not silence it; the next event opens a new
  one while something still fails. A result stays when its workflow no longer
  runs, because it was disabled or lost that trigger. Then delete its failed runs
  of that kind that are newer than the last success of the same kind, and close
  the issue. After a rename, replace the old name in the list. The mention comes
  from the `code_owner` answer, not from `CODEOWNERS`; change `MENTION` in the
  workflow to reach somebody else.
- **Not reported:** a failure of the report itself, which only the Actions tab
  shows; a failure that a later run of the same workflow has repaired before the
  report starts; a run that GitHub ends as `cancelled`, which a job that hits its
  `timeout-minutes` may be; and some runs of an invalid workflow file, which
  GitHub files under no workflow name.
- **Messages outside GitHub:** the same two moments also send a short message to
  Telegram (`notification_channel`), in a second step that alone holds the stored
  secrets. `scripts/send-notification.sh` sends it and is tested offline by
  `task test:send-notification`. Setup, the `# urgent` mark for Pushover and the
  test message are in [notifications.md](../guides/notifications.md).
- **Labels:** the report sets none, so the classification reconciler adds
  `needs-triage` to the issue as to any other. Leave it there.

## Issue classification reconciler

Two workflows keep each open issue's derived Tier (`tier:<value>`) and
`needs-triage` current. They implement the "Reconcile drift" half of
[ADR 2026-09-30](../decisions/2026-09-30-classify-issues-by-impact-risk-complexity-and-derive-the-tier.md)
D4 and D6, as amended by
[ADR 2026-10-01](../decisions/2026-10-01-store-the-tier-as-a-label-on-every-owner-type.md),
under which the Tier is a label on every owner type. The logic lives in
`scripts/classification-reconcile.mjs`, and `task test:classification-reconcile`
tests it hermetically. Both workflows are generated when
`project_management == 'github'`.

- **`classification-reconcile.yml`** walks open issues, reads Impact, Risk and
  Complexity in both storage shapes, and writes the Tier and `needs-triage`.
  Impact, Risk and Complexity are organization issue fields (a field wins over
  a same-axis label) or `impact:*`/`risk:*`/`complexity:*` labels. It derives
  the Tier with the policy reader's `deriveTier` over the repository's own
  `.devflow.toml` `[tier.matrix]` and never re-implements the matrix. Its
  triggers are `schedule`, `workflow_dispatch` (optionally a dry run), and
  `workflow_call`.
- **`classification-event.yml`** re-derives one issue when a human changes an
  input in the GitHub UI. It triggers on `issues` `opened, labeled, unlabeled,
  typed, untyped` and calls the reconcile workflow for that issue.

**Ownership.** This workflow pair is the only automated writer of the Tier
besides the skills (triage, track-work, breakdown), which set the Tier and
`needs-triage` in the same write that sets Risk or Complexity, and the opt-in
organization workflow ("Organization-wide walk" below), which runs the same
script with the CI App installation token and writes the same two labels
under the same rules. The reconciler writes only `tier:<value>` and
`needs-triage`, under `GITHUB_TOKEN` with `issues: write` (the organization
workflow under the App token). It never writes over an issue carrying
`tier:pinned` (it still maintains `needs-triage` there). It never writes
`tier:pinned`, `priority:*`, `priority-ai:*`, `rigor:*`, `strategy:*` or
`claim:*`.

The reconciler reports these cases and leaves the Tier, and the offending
input, as it is. `needs-triage` is still maintained unless an item says
otherwise:

- A pinned issue with two or more tier values (it never picks one), or with
  none.
- An unpinned Tier whose Risk or Complexity is missing (`cache-unverifiable`).
  Derive-on-read ignores that label anyway.
- A leftover `tier:adaptive`. The label is left for its migration (#1447);
  the derived Tier is still written beside it.
- A conflicted axis (two values, or two Type-bearing work-type labels
  without a native Type), or a retired or unknown value. A work-type label is
  Type-bearing when it is non-retired and its registry writers (its own, else
  its family's) include a human or agent writer; one written only by a tool,
  such as Renovate's `dependencies`, is never a Type. That axis
  does not count toward "triaged", so `needs-triage` stays. Recognized values
  come from the repository's `label-registry.json`; when that file is
  unreadable, every axis is unverifiable: `needs-triage` is left as it is and
  no Tier is written.
- An issue whose labels or field values span more than one page. It is
  skipped entirely, `needs-triage` included, rather than decided on a partial
  read.
- A repository whose reader cannot derive. Either the reader has no
  `deriveTier`, which is every repository whose vendored `dev-flow-support`
  predates [harmon-devkit#1248](https://github.com/evanharmon1/harmon-devkit/issues/1248), or the reader throws on the policy. Such a
  repository still gets `needs-triage` maintained, and the job never fails on
  an old reader.

**Event filter and the pin race.** Every `issues` event creates a run, but a
job whose `if` is false is skipped before a runner is assigned, and a skipped
job bills nothing. The event job starts only when all three hold:

- the sender is not a `Bot`;
- the sender is not listed in **`CLASSIFICATION_AGENT_LOGINS`**, a repository
  or organization variable holding a JSON array of agent logins (unset reads
  as an empty list);
- the event changed an input: an issue was opened, typed or untyped, or a
  `risk:`, `complexity:`, `impact:`, `area:`, `layer:`, `domain:` or
  work-type label was added or removed.

`tier:*` (including `tier:pinned`) and `needs-triage` are never inputs. A
human pins with two UI edits in either order (set the Tier label, add
`tier:pinned`), so a Tier or pin edit never starts a job and cannot be
overwritten mid-pin.

The remaining windows are narrow:

- A pin made while a job is already writing. Every Tier write is preceded by
  a read, made after the previous write, that shows no `tier:pinned`. On a pin
  the job stops its remaining Tier writes and reports the issue
  (`pin-appeared`). GitHub's label API has no compare-and-swap, so one round
  trip between that read and its write is the irreducible residual.
  `needs-triage` writes are not guarded, since it is maintained on pinned
  issues too.
- A scheduled run landing between the two pin edits. With the pin added first,
  it sees two tier values and reports them. With the Tier set first, it
  re-derives once, and the human's pin then restores the intended value.

After its Tier writes the job re-reads the issue once. Unpinned, the issue
must carry exactly one rung, the Tier derived from its inputs on that read.
A failed delete or a concurrent run's write breaks that, so one bounded repair
pass runs under the same pin guard; an issue still not exclusive after it is
reported (`tier-not-exclusive`) and fails the run. So does a guard or verify
read that spans more than one page (`pin-guard-indeterminate`), since it can
rule out neither a pin nor a second rung, and so does an API error the repair
does not heal, or any API error outside the Tier writes. A Tier write error
the repair heals is reported (`write-failed`) but is not a failure, and nor is
a pin that stops the Tier writes. Either way the walk moves on to the next
issue, and the run exits 1 after the whole list.

Every write, Tier or `needs-triage`, is decided from the most recent read of
the issue: `needs-triage` from the verify read when Tier writes happened,
otherwise from the read taken just before writing. The same one round trip
between that read and its write is the irreducible residual.

Label writes made with `GITHUB_TOKEN` start no workflow runs, so the
reconciler's own writes never re-trigger the event workflow. `edited` is
deliberately absent. `field_added`/`field_removed` are absent until actionlint
recognizes them ([harmon-init#1485](https://github.com/evanharmon1/harmon-init/issues/1485)),
so an organization repository's field edits are repaired by the schedule, not
instantly.

**Caller wiring.** `GITHUB_TOKEN` is repository-scoped, so each repository
runs the reconcile on its own schedule and walks only its own issues. The
schedule is **monthly** on an organization repository and **daily** on a
personal-account one, rendered from the owner type. The reconcile workflow's
`workflow_call` is for the repository's own `classification-event.yml`; a
call from another repository is not supported, because the job checks out
the calling repository and runs the script from there. The `use-token` and
`repositories` inputs and the `CLASSIFICATION_TOKEN` secret that v4.49.0
shipped for such calls are removed; an organization-wide walk is the
standalone workflow below.

The reconcile workflow always uses `GITHUB_TOKEN`. It declares no token input
and no secret, so no stored, long-lived token reaches it, whatever secrets the
repository or organization holds (no PAT, no stored secret).

**Organization-wide walk.** An organization that wants a daily walk of all its
repositories adds one standalone workflow to a private repository of the
organization (opt-in;
[harmon-init#1463](https://github.com/evanharmon1/harmon-init/issues/1463)).
Host it in a private repository, because a public repository's run logs and
job summaries would publish each walked private repository's issue numbers
and label changes; that is `<org>/.github` only when it is private.
It is an ordinary workflow that runs in the organization, not a call into
another repository's reusable workflow: a job that calls a reusable workflow
runs no steps, and GitHub redacts a job output that carries a secret, so a
token minted beside such a call could never reach the called workflow. The
hosting repository needs this one file and nothing else: no script, no
policy reader, no `label-registry.json` and no `.devflow.toml`. Its one job
mints an installation token from the CI GitHub App that already exists (the
same App `claude-*.yml` and `release.yml` use), checks out the repository that
carries the reconciler script, and runs the script, so the token is minted and
used in the same job:

```yaml
# A private repository of <org>: .github/workflows/org-classification-reconcile.yml
name: Classification Reconcile (organization)

on:
  schedule:
    - cron: "17 6 * * *"

permissions:
  contents: read

jobs:
  reconcile:
    runs-on: ubuntu-latest
    timeout-minutes: 15
    steps:
      - id: app-token
        uses: actions/create-github-app-token@bcd2ba49218906704ab6c1aa796996da409d3eb1 # v3.2.0
        with:
          client-id: ${{ vars.CI_APP_CLIENT_ID }}
          private-key: ${{ secrets.CI_APP_PRIVATE_KEY }}
          owner: ${{ github.repository_owner }}
          repositories: |
            <repository-a>
            <repository-b>
          permission-contents: read
          permission-issues: write
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          repository: <owner>/<repo>
          ref: <full-commit-sha> # <release-tag>
          persist-credentials: false
      - uses: actions/setup-node@820762786026740c76f36085b0efc47a31fe5020 # v7.0.0
        with:
          node-version: "24"
      - name: Reconcile Tier and needs-triage
        env:
          GH_TOKEN: ${{ steps.app-token.outputs.token }}
          RECONCILE_REPOSITORIES: >-
            <org>/<repository-a>
            <org>/<repository-b>
          RECONCILE_CALLER_CHECKOUT: "false"
        run: node scripts/classification-reconcile.mjs
```

- **The trigger.** A schedule only, with no `workflow_dispatch`, for the
  reason "Token scope" gives under "harmon-devkit skills propagation" below.
- **The token.** The App needs Issues: write and Contents: read on every
  listed repository. `repositories:` limits where the token reaches, to the
  listed repositories (bare names under `owner`, the same ones
  `RECONCILE_REPOSITORIES` names as `owner/name`), and the `permission-*`
  inputs limit what it may do there. It is used only by the reconcile step.
  `vars.CI_APP_CLIENT_ID` and `secrets.CI_APP_PRIVATE_KEY` must be visible to
  the hosting repository (an organization variable and secret whose access
  list includes it, or repository-level copies); `repositories:` and the
  `permission-*` inputs limit the minted token, not the key.
- **The script's source.** `<owner>/<repo>` is the repository that carries
  `scripts/classification-reconcile.mjs` and its policy reader. It is checked
  out with the run's own `GITHUB_TOKEN`, no secret and no persisted
  credentials, so it must be public or otherwise readable without one. Pin it
  by full commit SHA with the release tag as a trailing comment: a tag follows
  wherever it is moved, so a workflow that uses one trusts whoever can move it.
  Nothing bumps that `ref:` automatically, because Renovate updates `uses:`
  lines, not a `with: ref:`. Move it whenever the organization takes a new
  release of `<owner>/<repo>`, so the daily walk and each repository's own
  runs use the same script, and take the SHA from the tag in that repository,
  for example `gh api repos/<owner>/<repo>/commits/vX.Y.Z --jq .sha`: a SHA
  copied from elsewhere can name a commit that exists only in a fork.
- **The foreign checkout.** `RECONCILE_CALLER_CHECKOUT: "false"` tells the
  script that the checkout is not the repository it runs in. It then treats
  no walked repository as the checkout, reads every listed repository's
  `label-registry.json` and `.devflow.toml` through the contents API, and
  refuses an empty `RECONCILE_REPOSITORIES` with one error before any API
  call, so the hosting repository is walked only when it is listed. Run it
  from the root of its checkout (no `path:` on the checkout step): it finds
  its policy reader relative to the working directory, and run from
  elsewhere it derives no Tier and still exits 0.
- **Loops.** Label writes made with the App token do start workflow runs,
  unlike `GITHUB_TOKEN`'s, but their sender is a `Bot`, so each repository's
  event job is skipped (see "Event filter and the pin race").

A repository is only ever judged by its own registry and its own policy. A
repository running its own copy uses its checkout; every repository of the
organization walk, and any other repository in a list, has its
`label-registry.json` and `.devflow.toml` read from its default branch
through the contents API, which is why the token needs Contents: read there.
A registry it cannot read makes every axis unverifiable there (no
`needs-triage` change), and a policy or matrix it cannot read makes the Tier
not derivable there (no Tier write); each is reported once per repository.
The reader code is always the checkout's: it is the function, not the policy.

**Minutes model.** The organizations are on the Team plan with a shared pool,
and most of their repositories are private. A job bills at least one full
minute, and GitHub emits one `labeled` event per label. Expected monthly cost:

| Source | Estimate |
|---|---|
| Monthly schedule (15 private organization repositories × 1 run × 1 min) | ≈ 15 min |
| Event jobs: agents writing under a human login and human UI edits (a burst of label events on one issue collapses to at most two jobs through the per-issue concurrency group) | ≈ 100–150 min |
| **Organizations, total (shared Team pool)** | **≈ 115–165 min** |
| Personal-account repositories, daily: 3 private ≈ 90 min of the personal account's own quota; public repositories run free | ≈ 90 min |

Agent sessions that write under the maintainer's own login look human to the
filter, which is the main event cost. Agents with a login of their own belong
in `CLASSIFICATION_AGENT_LOGINS`. An opt-in daily organization workflow
would add about 30 min/month per organization.

## Root-only vs template-shipped workflows

Most root workflows are the rendered form of a `template/` twin and must be
edited in lockstep (AGENTS.md, "Dogfood parity"). A few are **root-only**: they
exist because harmon-init sits inside harmon-platform, and a generated repo has
no such edge. `close-milestone-on-release.yml`, `sync-harmon-devkit.yml`,
`publish-harmon-devcontainer.yml`, `remote-bootstrap.yml`, and
`macos-bash-compat.yml` are root-only;
they have no `template/`
counterpart, and the dogfood checks are
twin-driven (they walk `template/`), so root-only files are correctly invisible
to them. Do not add a twin to make them "consistent".

The reverse case exists too: `security-audit-fix.yml` is **template-only**. It
renders for `use_node` profiles, and harmon-init's root has no Node manifest
(`use_node` is off in `.dogfood-answers.yml`), so it has no root twin and
nothing to remediate. In a generated Node repo it runs daily (`schedule`) and on
`repository_dispatch` (`event_type=security-audit-fix`) — deliberately never
`workflow_dispatch`, because it mints the CI App token
(`CI_APP_CLIENT_ID` + `CI_APP_PRIVATE_KEY`). A credential-free `audit` job runs
`task security:audit` and, when it fails and the Node-only `scripts/security-audit.sh` fails too,
`task security:audit:fix -- --skip-refused`; a `publish` job applies the resulting two-file patch and opens
or updates **one** rolling draft PR on `bot/security-audit-fix` listing each
advisory, its floor or refusal reason — publishing only onto the commit the
`audit` job ran on (`GITHUB_SHA`); when `main` has moved, it publishes nothing
and the next run re-audits. It never merges, and the PR `security` gate is
subject to the same reviewed, expiring dev-only allowances as the fix helper;
an allowed-only audit produces no PR. `task test:security-audit-fix` unit-tests the shipped
helper from the root; the rendered workflow and task are validated by
`task test:template`.

## harmon-devkit skills propagation

harmon-init vendors harmon-devkit's shared agent skills at a released tag
(`.skills-sync.yaml` and its template twin). `sync-harmon-devkit.yml` automates
everything between the two intentional release gates:

```text
human merges harmon-devkit's release PR  ->  stable tag
        | repository_dispatch (harmon-devkit-released)
harmon-init validates the tag, pins it, vendors, verifies, opens/updates ONE PR
        |
human merges the sync PR, then harmon-init's release PR
```

- **Triggers:** the dispatch and a daily reconciliation `schedule`, so a dropped
  dispatch cannot leave the pin stale. One `concurrency` group serializes them.
  There is deliberately **no `workflow_dispatch`** — see "Token scope" below.
- **Trust:** the payload tag is untrusted. `scripts/sync-devkit-release.sh`
  checks its shape in pure shell (no regex a newline can split), then confirms
  the release exists upstream and is neither a draft nor a prerelease, before
  anything is written. It reaches the helper only through the environment.
- **Token scope:** the checkout keeps `persist-credentials: false`; the App
  token authenticates only the individual `git` calls that talk to origin, via
  a process-scoped credential helper, and the sync and verification targets run
  with `GH_TOKEN` scrubbed. A contents:write credential is therefore never
  visible to the copier renders, `npx`, and `uvx` that `task verify` spawns.
  The workflow is not `workflow_dispatch`-able for the same reason: GitHub
  would run the *selected ref's* workflow definition, so an unreviewed branch
  could rewrite the token-minting step itself — a checkout pinned to `main`
  cannot help, because the token exists by then.
- **Base integrity:** the checkout is pinned to `main`, and the run refuses to
  start unless `HEAD` is `main` and `main` matches `origin/main` — so a
  force-push can never publish unrelated local commits under a bot title. An
  origin that cannot be reached aborts rather than being read as "no sync PR is
  in flight".
- **Schema parity:** after vendoring, mirror registry-named schemas from
  `dev-flow-support/assets/schemas/` into `ai/schemas/` and existing template
  twins before scope validation and verification; missing sources abort the sync.
- **Pin parity:** `task test:skills-pin-parity` (in `verify` and CI) fails when
  the root and template manifests pin different tags. The `verify:skills*` drift
  checks cannot see this — both read only the root manifest — so a pin edited in
  the template twin alone would otherwise ship a stale pin to generated repos
  and surface only when the next sync run aborts. Root-only: a generated repo
  has one manifest and nothing to compare.
- **Fail-closed:** the run aborts before any push if the two pins already
  disagree, if the tag would move the pin *backwards* — measured against the
  newest tag in flight, so a delayed dispatch cannot drag an open sync PR back
  either; only a manual run may downgrade, as the recovery path off a bad
  release — if `task sync:skills` writes a path outside the manifests,
  provenance, and managed skills, or if `task verify:skills:offline`,
  `task security:secrets`, `task verify:skills`, or `task verify` fails.
  gitleaks runs *before* the push, not just on the PR: this step vendors files
  from another repository, and a pushed secret needs rotating whether or not
  the PR ever merges.
- **Generated consumers:** the scheduled downstream sync runs the consumer's
  `task check`, both skills-drift checks, schema validation, and secret scan
  against the committed candidate before it changes the bot branch or its PR.
  The helper refuses a validation command that changes that candidate tree. A
  failed gate writes the validated upstream tag and gate name to the Actions
  step summary, so maintainers can repair the compatibility issue and retry
  without chasing a red sync PR.
- **One rolling PR:** a deterministic `bot/sync-harmon-devkit` branch, rebuilt
  from `main` every run, so a newer release supersedes an open sync PR instead
  of opening a second one. Replaying an event after the PR merged is a no-op;
  replaying it while the PR is open compares trees and leaves the branch alone,
  so the daily schedule never force-pushes an identical commit or re-triggers
  the PR's checks.
- **Recovery:** send the dispatch by hand (it always runs the default branch's
  definition, unlike `workflow_dispatch`) —

  ```bash
  gh api repos/evanharmon1/harmon-init/dispatches \
    -f event_type=harmon-devkit-released \
    -f 'client_payload[tag]=v0.9.0' \
    -f 'client_payload[allow_downgrade]=true'   # only to roll back a bad release
  ```

  — or run it locally with `task sync:devkit-release -- vX.Y.Z`. A sync PR
  closed by hand is re-opened from the pushed branch on the next run.
- **Never merges.** Not the sync PR, not either repository's release PR.

Renovate keeps its approval-gated harmon-devkit rule as a passive stale-pin
signal and manual fallback. Being Dependency Dashboard-gated, it never opens a
pin PR unattended — but that is not mutual exclusion, and nothing enforces one:
the workflow's `concurrency` group serializes only its own runs, and the helper
looks only for `bot/sync-harmon-devkit`. **Approving the dashboard item while
the automation is healthy therefore produces two PRs for the same bump.** The
duplicate is not silently wrong — Renovate cannot vendor the skills, so a
ref-only pin change fails `verify:skills` until a human finishes it — but the
operational rule is to leave the item unapproved unless the automation is
broken and you are deliberately falling back to the manual route.

The harmon-devkit side of the edge (emitting the dispatch on release) lives in
that repository's `release.yml`.

## Shfmt migrations

**Update shfmt** runs on Saturdays at 07:41 UTC or on a manual
`repository_dispatch` event. Both use the workflow definition on `main`.
To request a real run, use
`gh api repos/evanharmon1/harmon-init/dispatches -f event_type=update-shfmt`.
It selects the newest stable release at least three days old.
Renovate leaves the four managed pin files to this workflow for shfmt only.
Generated repositories retain their own Renovate policy.

Both local preview commands work on committed HEAD in a temporary clone and
never publish. Both execute the downloaded host binary starting with its
`--version` check. The clone keeps ordinary edits out of your working tree.
The binary still has your user permissions and can access files and services
available to your account. Matching GitHub's asset digests establishes which
release bytes you received. You still trust the publisher when running them.

To inspect the patch in isolation, run this from a trusted clean checkout.
It streams the committed tree into a disposable container using the pinned
toolchain image. It mounts no home directory, Git configuration, credential
store, workspace or Docker socket. Network access is needed for the public
release API and assets. Use a public source tree since the formatter can read
the entire snapshot and has network access.

```bash
image=$(awk '$1 == "FROM" {print $2; exit}' .devcontainer/Dockerfile)
git archive HEAD | docker run --rm -i --user vscode --cap-drop=ALL \
  --security-opt=no-new-privileges --entrypoint bash "$image" -euc '
    cd "$(mktemp -d)"
    tar -xf -
    git init -q -b preview
    git add -f .
    git -c user.name=Preview -c user.email=preview@example.invalid commit -qm snapshot
    python3 -B scripts/update-shfmt.py
  '
```

Inspect the printed pin and formatting diff. With no eligible release, the
preview reports that and exits. For a historical rehearsal, use the commit
before a migration in place of `HEAD` in the archive command. The snapshot
commit lives only in the container. No GitHub branch or PR is created.

For a direct host preview when you trust the release, choose one command.

```bash
# Inspect the patch without running the full verification suite.
python3 -B scripts/update-shfmt.py
# Repeat with the same checks used before publication.
python3 -B scripts/update-shfmt.py --verify
```

The script compares all four Linux and macOS binaries against the SHA-256
digests in GitHub release metadata before using the host binary. It updates
both setup actions, the macOS workflow and the image version. It runs the
repository formatter twice, preserving vendored skills. A second diff change
or a failed `task verify` stops publication. Verification includes shell lint,
pin pairs, dogfood parity and all rendered template profiles.

A separate read-only job checks the proposed shell edits before publication.
It uses the workflow's main checkout and its existing shfmt, never the
candidate executable. The trusted formatter must print the same Bash source
for each original and proposed file. The check also preserves the shebang,
line boundaries and non-whitespace bytes except for explicit separators
after `esac` before `do` or `}` as in the 3.15.0 migration. This conservative
test can reject a valid future migration and cannot prove behavioral
equivalence for every script. Inspect a refused diff manually. A failed
comparison stops the workflow before it creates a branch.

The validator emits a SHA-256 digest of the exact proposal bytes. The
publisher requires that digest to match before it processes the proposal,
recomputes the pins independently and preserves tracked file modes.
Only after validation can a separate job mint the CI App token with
Contents, Pull requests and Workflows write access. The macOS pin lives in a
workflow. The read-only workflow token never publishes. The App opens a
draft for normal PR CI and human review. Inspect the pins first. If a second
commit exists, review its full diff and use `git show -w HEAD` on the checked
out PR to isolate syntax changes such as separators after `esac`. Check
quoting, redirects, here-documents and comments in the full diff, including
template copies. Run the affected scripts' tests if behavior is uncertain.

- No eligible release or an open updater or Renovate shfmt PR means no new
  proposal. Resolve the existing PR first. Closing an App draft unmerged
  skips that version before binary downloads and verification. A newer
  eligible release proceeds normally. The publisher rechecks both conditions
  in case a PR changed during preparation. Local previews ignore PR state.
- On a download, checksum, rendering or verification failure, inspect the
  prepare log, reproduce locally and fix the cause before dispatching again.
  Never copy an unverified digest into the pins.
- If draft creation failed after branch creation, retry on the same base.
  Publication can reuse an exact matching `bot/update-shfmt-<version>`
  branch. If the branch or base changed, inspect the commits and preserve
  human work. Finish the existing PR manually or have the maintainer move
  conflicting work aside before retrying. The updater never force-pushes.

## Shared devcontainer publication

The root-only `images/devcontainer/` producer and
`publish-harmon-devcontainer.yml` own the common Harmon development toolchain.
Pull requests build candidates without registry credentials; trusted `main`
runs publish immutable source tags and validate anonymous pulls before the
least-privilege CI App token is minted for pin propagation. The complete image,
overlay, bootstrap, monotonic-update, and rollback contract is documented in
[devcontainer-image.md](devcontainer-image.md).

The same producer directory also owns the **remote** path: the install scripts
under `images/devcontainer/install/` and the pins in
`images/devcontainer/versions.env` are run both by that Dockerfile and by
`bootstrap-remote.sh` on a cloud VM that cannot pull the image at all. That is
why a change under `images/devcontainer/` triggers `remote-bootstrap.yml` as
well as the publisher. The bootstrap also installs the agent posture from
`.devcontainer/agent/agent-autonomy.sh` and `.devcontainer/config/agent/`, so a
change under either triggers `remote-bootstrap.yml` too — see
[remote-environments.md](remote-environments.md).

## Authentication

CI workflows authenticate as the **`evanharmon1-ci` GitHub App** (short-lived
tokens minted at runtime), not a PAT — see [security.md](security.md).
The classification reconciler is the exception: it runs on the
repository-scoped `GITHUB_TOKEN` with `issues: write` (see
[Issue classification reconciler](#issue-classification-reconciler)), and an
organization-wide walk mints an App installation token in its own job and
pins its script's source by a `ref:` that Renovate does not bump. The
[failed-run report](#failed-run-report) also uses only `GITHUB_TOKEN` for GitHub,
with `issues: write`; the secrets of its chat are for the message alone.
Third-party actions are pinned by commit SHA and bumped by Renovate.

## Bootstrap Ubuntu digest updates

Renovate normally waits three days before proposing an update. For Ubuntu
digest updates in the root `.github/workflows/remote-bootstrap.yml` only,
`timestamp-optional` keeps that wait when a timestamp is available. A missing
timestamp can otherwise leave the age check pending indefinitely
([Renovate #45236](https://github.com/renovatebot/renovate/issues/45236)).

Without a timestamp Renovate can propose a fresh digest immediately. Before
merging, match the proposed digest to the Ubuntu 24.04 tag on Docker Hub and
confirm it was published at least three days ago. If the age cannot be
verified, hold the PR. Remove the exception once Renovate reliably reports
the digest timestamp. Generated projects do not inherit this exception.

## Releases

release-please opens a rolling release PR from conventional commits; merging it
cuts the tag, GitHub release, and CHANGELOG. Nothing auto-releases on a normal
merge.

TODO: document deployment targets/environments here once they exist; the deploy
how-to lives at [../guides/deploying.md](../guides/deploying.md).

## Runners

Generated workflows route every job through one of five classes. A class names
the reason for different placement; its JSON string or array value selects a
runner label set. Provider names never belong in routing variable names.

| Class | Variable | Jobs / requirement | Fallback chain |
|---|---|---|---|
| default | `CI_RUNS_ON` | `changes`, `check`, `repo-guards`, `devcontainer-permissions`; aggregates and every job not in another class | `CI_RUNS_ON` → rendered default |
| browser | `BROWSER_RUNS_ON` | Real-browser tests: `e2e`, `a11y`, `lighthouse` | `BROWSER_RUNS_ON` → `CI_RUNS_ON` → rendered default |
| image-build | `IMAGE_BUILD_RUNS_ON` | Docker/devcontainer builds and container smoke/assertion tests | `IMAGE_BUILD_RUNS_ON` → `CI_RUNS_ON` → rendered default |
| multicore | `MULTICORE_RUNS_ON` | measured core scaling past the default size at roughly flat per-job cost | `MULTICORE_RUNS_ON` → `CI_RUNS_ON` → rendered default |
| isolated | `ISOLATED_RUNS_ON` | Long-lived secrets, attacker-writable bodies, deployments and API-only automation | `ISOLATED_RUNS_ON` → `"ubuntu-latest"` only |

Default falls back from `CI_RUNS_ON` to the rendered `ci_runs_on_default`.
Browser, image-build and multicore fall back from their class variable to
`CI_RUNS_ON`, then that rendered default. The rendered default is `"ubuntu-latest"` for
GitHub-hosted profiles or the configured JSON label list for self-hosted profiles.
Existing merge-group GitHub-hosted pins remain. Root-only `remote-bootstrap.yml`
`bootstrap` uses image-build because its stock container requires Docker;
root-only `macos-bash-compat.yml` pins `macos-26` directly because its job
exists specifically to exercise Apple `/bin/bash` 3.2 and BSD userland.

Isolated uses `${{ fromJSON(vars.ISOLATED_RUNS_ON || '"ubuntu-latest"') }}`
on every profile: it never inherits `CI_RUNS_ON` or the rendered default.
Its host must be destroyed with the job, and its label set must not contain
`self-hosted`. A disposable container on a persistent homelab host does not
satisfy that boundary. The fallback can consume GitHub Actions minutes on private
repositories even when their default pool is a homelab. The target shared-cache
rule requires setup `cache: "false"` for secret-holding/deploying jobs, except
`deploy-preview.yml` `deploy`: it builds the PR's own code, so cache poisoning
grants nothing the PR does not already have. The credential-holding
skills-sync job disables the shared cache in Node profiles.

**Self-hosted update note:** With `ci_runner: self-hosted`, isolated-class jobs
now default to GitHub-hosted runners instead of the self-hosted default pool.
This includes web-app `codegen-guard`, the `claude-*` jobs, Terraform plan/apply and PR comments, deployment jobs and
`closing-keywords`. They consume Actions minutes. Terraform that needs endpoints
reachable only on a private network cannot run on those GitHub-hosted runners;
configure a suitable disposable isolated pool before using that path.

**Public update note:** After updating to the release that adds
`MULTICORE_RUNS_ON`, a public repository must re-run `task setup:github`.
This creates the repository-level `MULTICORE_RUNS_ON` `"ubuntu-latest"`
override, which shadows any organization value.
`task status` reports the missing override.

The [routing spec](https://github.com/evanharmon1/harmon-init/blob/main/specs/runner-routing-classes.md)
owns the exhaustive job assignments and expressions; the
[ADR](https://github.com/evanharmon1/harmon-init/blob/main/docs/decisions/2026-10-18-route-ci-jobs-by-class.md)
records the trade-offs.

### Job-private filesystem contract

CI may run on persistent self-hosted runners. Only `$GITHUB_WORKSPACE` and
`$RUNNER_TEMP` are treated as job-private; the runner empties `$RUNNER_TEMP`
for each job, while files elsewhere can survive and affect another job or
repository. Package-manager and tool-cache setup must not write global
configuration (`pnpm`/`npm`/`yarn config`, `~/.npmrc`, or
`~/.config/<tool>`), pass a persistent store override, or construct a
supposedly private store path from `$GITHUB_WORKSPACE/..`. The shared setup
action therefore puts pnpm's store under `${RUNNER_TEMP}/.pnpm-store` through
`npm_config_store_dir` (pnpm 10) and `PNPM_CONFIG_STORE_DIR` (pnpm 11+),
both exported to the same job-private base. Setup fails closed unless pnpm
reports that base and an effective store path beneath it. A pnpm install that
reports `ERR_SQLITE_ERROR` (including pnpm’s wrapped `ERR_PNPM_ERR_SQLITE_ERROR`)
and `database disk image is malformed`
retries once with a newly created directory under `$RUNNER_TEMP`; unrelated
failures do not retry, and a failed retry fails setup. The job summary identifies
dependency setup and the original diagnostics remain in the job log. The
observed e2e failure had this signature before tests started. An isolated
pnpm 11.10.0 fixture reproduced the malformed-image error by damaging a SQLite
index page; it does not establish the historical failure’s cause. Earlier shared-store isolation fixes
addressed a separate, already resolved risk.

Global Git identity and `safe.directory` settings are explicit exceptions.
Workflows set only deterministic, non-secret values needed by the current job;
they do not redirect a mutable package cache, and they disappear with a
recreated runner rather than becoming repository state.

### Variable hierarchy and precedence

For each routing variable, a repository value shadows the organization value
of the same name. Class fallback is a separate step: browser/image-build/multicore may
inherit `CI_RUNS_ON`, while isolated may not. Empty or inaccessible variables
use the next tier; nonempty invalid JSON is an error.

`task setup:github` reconciles all five routing variables, as described below.

### Reconciliation and lifecycle

`task setup:github` reconciles `CI_RUNS_ON`, `BROWSER_RUNS_ON`,
`IMAGE_BUILD_RUNS_ON`, `MULTICORE_RUNS_ON` and `ISOLATED_RUNS_ON` through `scripts/setup-github.sh`.
On private/internal repositories, a missing repository variable is created only
when its value flag is supplied. Existing values are preserved unless that
variable's value and replacement flags are supplied together, subject to the
isolated-runner invariant below. No ownership is inferred from a JSON shape.

| Variable | Value flag | Replacement flag |
|---|---|---|
| `CI_RUNS_ON` | `--ci-runs-on` | `--replace-ci-runs-on` |
| `BROWSER_RUNS_ON` | `--browser-runs-on` | `--replace-browser-runs-on` |
| `MULTICORE_RUNS_ON` | `--multicore-runs-on` | `--replace-multicore-runs-on` |
| `IMAGE_BUILD_RUNS_ON` | `--image-build-runs-on` | `--replace-image-build-runs-on` |
| `ISOLATED_RUNS_ON` | `--isolated-runs-on` | `--replace-isolated-runs-on` |

A replacement flag requires its corresponding value flag. `task setup:github`
supplies the rendered CI runner answer; pass additional class flags after `--`,
for example `task setup:github -- --browser-runs-on '"ubuntu-latest"'`.

Public repositories always receive all five repository-level overrides as exact
`"ubuntu-latest"`, even without value or replacement flags. Missing values are
created and differing values are replaced, including malformed existing isolated
selectors. These overrides are written before existing/inherited isolated checks,
so organization-level routing cannot send public jobs to a persistent pool.

Requested unsafe or unsupported `ISOLATED_RUNS_ON` selectors fail before any
GitHub access or write, including on public repositories. The invariant refuses
`self-hosted` labels case-insensitively, including labels inside object selectors.
On private/internal repositories, an existing self-hosted isolated value fails
unless the same run supplies a safe value and `--replace-isolated-runs-on`;
unsupported existing selectors also fail closed. A readable unsafe or unsupported
organization isolated value fails only when actually inherited, with no repository
override. A safe repository override shadows it and produces a warning instead.
Unreadable or incomplete organization inventory is reported as unknown and does
not fail the run. Ask the organization's routing owner to repair an inherited
value, or supply a safe repository override. Passing the label check does not
prove host isolation: custom pools still require operator attestation that the
host is destroyed with the job.

For `harmon-init` itself (as a public root repository), setup creates or replaces
all five repository routing variables with `"ubuntu-latest"`. Workflow routing
uses these repository values, shadowing organization routing while retaining the
GitHub-hosted fallback.

### Security boundaries

Editing a routing variable changes runner placement at runtime without a commit
or a reviewed diff. **Do not point a public repository at a persistent self-hosted
runner.**
Workflows here already refuse to check out fork-controlled code on the trusted
aggregate job, but that contract bounds one specific job — it does not make a
long-lived runner safe for untrusted contributions generally. A fork PR that can
execute anything on a persistent runner can read its filesystem, its
credentials, and whatever the previous job left behind.

Before setting `CI_RUNS_ON` to a self-hosted value, audit every workflow for
`pull_request_target` and for any step that runs code from the PR head. Keep
untrusted-contribution workflows on GitHub-hosted runners.
