# AGENTS.md

This file provides guidance to AI coding agents (Claude Code, Gemini CLI, GitHub
Copilot, Codex, etc.) working in this repository. `CLAUDE.md`, `GEMINI.md`, and
`.github/copilot-instructions.md` are symlinks to this file — edit only `AGENTS.md`.

## Project Overview

Harmon Init is a **Copier project template** that scaffolds new repos with
pre-configured DevOps tooling, CI/CD, linting, security checks, git hooks, and task
runners — and can also be applied to existing repos to standardize them. This is NOT
an application; it is a template repository used via the
[Copier](https://copier.readthedocs.io/en/stable/) templating tool.

Repo: https://github.com/evanharmon1/harmon-init — see
[docs/index.md](docs/index.md) for the documentation map,
[docs/architecture/index.md](docs/architecture/index.md) for the architecture,
and [DESIGN.md](DESIGN.md) for design/UX intent.

## Review guidelines

For code reviewers, including `@codex review`: use
[docs/review-guidelines.md](docs/review-guidelines.md) for the full guidance
and repository-specific invariants. The shared defaults below are generated
from that file; edit it, then run `task render:review-guidelines`.

<!-- BEGIN RENDERED REVIEW GUIDELINES -->
### Review priorities

Weigh, in this order:

1. **Correctness and contracts.** Does the change do what it claims, on every
   path a reader can reach — including the ones it did not add tests for? Does
   it keep every existing contract: exit codes, file formats, documented
   behaviour, and repository-specific invariants?
2. **Trust boundaries and data.** Authorization bypasses, inputs trusted where
   they should be verified, data-loss or corruption paths, unsafe rollback or
   migration behaviour, secrets reaching logs or arguments.
3. **Failure modes.** Empty state, partial failure, timeouts and retries, races
   and ordering, degraded dependencies — what happens when a step the happy
   path assumes does not hold.
4. **Hidden coupling.** Twins and copies that must move together, assumptions
   another file relies on, tests that pass for the wrong reason.
5. **Fit.** Consistency with this repository's conventions and documentation,
   adequate test coverage (regression tests for anything fixed), documentation
   the change should have updated, and needless complexity where a simpler
   design would do.

Avoid:

- **Style nits.** Formatting and naming are the linters' job; report a name
  only when it will mislead a reader.
- **Speculation.** Tie every finding to concrete files and lines, and to a
  trigger you can support from the code. If the change looks safe, say so
  directly rather than inventing a finding.
- **Repeated findings.** Do not re-raise a finding already answered in-thread;
  read the reply and only revisit it with new evidence.
- **Restating the diff.** Describe the defect and its consequence, not what the
  change does.
- **Scope creep.** Review the change in front of you; pre-existing defects it
  does not touch are observations (P3) unless the change makes them reachable.

### Severity scale

Label every finding with a priority, as its first token. Use this scale:

```text
  P0 — a defect that breaks correctness, security, or data integrity in
       ordinary use, or that breaks an existing contract. Merge-blocking.
  P1 — a real defect or materially wrong design decision with a plausible
       trigger. Merge-blocking unless argued down with evidence.
  P2 — worth knowing, but not merge-blocking: hardening, edge cases behind
       unlikely preconditions, maintainability, non-critical test gaps.
  P3 — cosmetic or purely informational: a naming or wording choice that
       will mislead a reader, an observation with no defect behind it.
       Never gating. The no-style-nits rule above still binds — P3 is the
       floor for findings worth stating, not a licence to report nits.
```

**Calibration.** Check a P1 against these before applying it. They draw the
line; they never license inflating a finding to be heard or softening one
because it does not gate.

- **P2, not P1:** a race or ordering bug that needs two rare events together
  and moves no money or data. State the trigger and why it is rare.
- **P2, not P1:** behaviour in code the change touches that already exists at
  the merge base and that the change does not widen. Say "pre-existing at
  base" in the finding. In code it does not touch, Scope creep above applies.
- **P2 or P3, not P1:** documentation wording, or doc/code drift, that would
  not lead an operator to a wrong action.
- **P1 stays P1:** a defect the change introduces or widens that moves money
  twice or in the wrong direction, crosses a tenant boundary, loses data, or
  leaves drift that would lead an operator to a wrong action — a value that
  breaks a configuration, an unverified safety claim an operator would rely on.

Only P0 and P1 gate the local loops; P2s are reported in full and carried into
the pull request description, never withheld for being non-gating; P3s are
reported as P3s. Use these four labels and no others. **A label is a
hypothesis; the adjudicated severity is the verdict**, whichever reviewer
produced it — the reader verifies each finding against the code, fixes what is
confirmed, and records the evidence for what is declined. A finding badged off
this scale, or not badged at all, is adjudicated as at least a P2, never
dropped for being unrecognized.

### Standardize profile

When the PR description has a `## Review scope` section naming the
`standardize` profile, apply this profile; otherwise the default guidance applies.

Run a STANDARDIZE-APPLICATION review. Judge whether the requested harmon-init
release was applied appropriately to this repository: repository customizations
are preserved, conflicts and `.rej` files are resolved, answers are correct for
this repository, intentional divergences stay intentional, renames are handled,
repo-only tasks and workflows remain wired, version pins agree, and the
repository's actual stack and deployment edge cases still work.

Treat template content as given when reviewing its application. The default
disposition for a finding about template content is **filed upstream**: this
sets where the fix is made, never the finding's severity. A confirmed P0 or P1
that affects this repository still blocks the lane. It needs a repository-local
override, a release choice that avoids the defect, or escalation; file the
template defect upstream as well. Do not downgrade a finding because its fix is
upstream.
<!-- END RENDERED REVIEW GUIDELINES -->

## Hard Rules

Non-negotiable, regardless of any autonomy granted elsewhere in this file:

- **Never write to a password manager or credential store unprompted.** Do not
  create, modify, archive, or delete anything in 1Password (items, fields,
  vaults — via the `op` CLI or any other means), OS keychains, or any other
  secret store unless the user explicitly requested that specific write in the
  current conversation. Even when asked, restate exactly what will be written
  and get confirmation before executing — announcing intent and proceeding in
  the same turn is not consent. Read operations (`op read`, `op item list`,
  `op inject` over existing references) are fine.
- **Never make generated output depend on paid or trial-only SaaS by default.**
  Any third-party service that requires an account, app installation, trial, or
  payment must be an explicit Copier opt-in that defaults off, with its free-tier
  and private-repository limitations documented next to the question.
- **Never reference harmon-dotfiles or chezmoi in shipped output.** harmon-init,
  harmon-devkit, and harmon-infra are independent of the personal dotfiles repo
  and of chezmoi: nothing they ship — here, everything under `template/` plus
  the consumer-facing text in `copier.yml` — may name either or hardcode a path
  into somebody's dotfiles checkout (`~/.dotfiles/…` leaks the same setup
  without naming the repo), and none of them may require dotfiles to be
  installed, present, or accommodated. A consumer
  cannot read that repo, so rationale belongs in harmon-init rather than cited
  offsite, and content this repo owns is never described as kept "in sync" with
  it. The permitted coupling is one-way and optional: harmon-dotfiles may pull
  from these repos at a pinned tag; they never point back. Root-only mentions
  that ship to nobody (the sibling-repo lists, the "related repos" tables)
  create no dependency and are fine — which is why
  `test:template-independence`, the guard that enforces this, scans `template/`
  and not the whole repo.

## harmon-platform

One of four repos in **harmon-platform** (Evan's developer & DevOps platform + homelab):
[**harmon-init**](https://github.com/evanharmon1/harmon-init) (this repo — the template),
[harmon-devkit](https://github.com/evanharmon1/harmon-devkit) (boilerplates/scripts/AI assets),
[harmon-dotfiles](https://github.com/evanharmon1/harmon-dotfiles) (chezmoi dotfiles),
[harmon-infra](https://github.com/harmonops/harmon-infra) (homelab IaC). See the README for the full table.

Applying or auditing these standards against another repo is driven by the
**`standardize-repo`** Claude skill in harmon-devkit
(`ai/skills/repo/standardize-repo`): it wraps `copier` to scaffold a new repo,
adopt the template into an existing one, or audit a repo for drift — and carries
the authoritative repo-conventions catalog.

## Two-Layer Architecture

1. **Root level** — Config for developing/maintaining the template itself
   (`Taskfile.yml`, `lefthook.yml`, `.github/workflows/`, etc.). The root layer
   dogfoods the same conventions the template generates.
2. **`template/` directory** — The Copier template root (`_subdirectory: template`
   in `copier.yml`). Everything here becomes the generated project. Files ending in
   `.jinja` have variables substituted; jinja conditionals in file/directory names
   control inclusion.

Root lint tasks deliberately exclude `template/` (jinja files are not valid
YAML/Markdown). The **rendered** output is validated by `task test:template:*`.

**Dogfood parity — edit both layers in lockstep.** Most root files have a
`template/` counterpart they are the rendered form of (e.g.
`.devcontainer/Dockerfile` ↔ `template/[% if devcontainer %].devcontainer[% endif %]/Dockerfile`,
`.github/workflows/devcontainer-build.yml` ↔ its `…devcontainer-build.yml….jinja`).
A change to one MUST be applied to the other in the same PR, or the template and
the dogfood drift — the repo stops practicing what it ships, and `task
test:template` will not catch it (it validates the *rendered* template against
itself, not against the root copy). The root form is the template rendered with
harmon-init's own answers (e.g. `[[ ci_runner_labels ]]` → `[ "ubuntu-latest" ]`),
and template-only logic (`[% if … %]`, `${VERSION}` arg substitution) collapses to
its concrete value. When you touch a templated file, grep for the sibling and edit
both.

**The answers the root layer is a render of are checked in** at
`.dogfood-answers.yml`. It is NOT a `.copier-answers.yml` — harmon-init is the
template, so it has no copier operation of its own and `copier update` can never
target it. When the root adopts (or drops) a template option, change that file in
the same PR, or the drift tooling below reports noise instead of drift.

Three checks cover the two layers, in increasing looseness:

| Check | Scope | Gate? |
|---|---|---|
| `task test:dogfood-parity` | **verbatim** twins (no `.jinja`) — byte-equality | yes (`verify` + CI) |
| `task test:dogfood-structure` | **jinja** twins — every rendered heading/task exists in the root copy | yes (`verify` + CI) |
| `task audit:dogfood` | **jinja** twins — full text diff | no, a report |

Verbatim twins are copied into generated repos byte-for-byte, so a fix applied to
only one side fails the parity gate instead of silently shipping stale content
downstream. Jinja twins can't be byte-compared — the root copy is a render and
legitimately diverges in prose — so the gate is narrowed to *structure*: if the
template grows a section or a task, the root should have gained one too. That
catches the direction drift actually travels (you edit `template/` to ship a fix
to consumers, and nothing fails when the root copy is forgotten); it does **not**
catch changes inside a task body or paragraph. For those, run `task
audit:dogfood` — before a release, or whenever a change spans both layers — and
read the diff. Intentional divergences are allowlisted, **with reasons**, in each
script.

The **shared skills** are vendored into `.claude/skills` (so the devcontainer and
cloud claude-* workflows can use them); the canonical copies live in harmon-devkit
under `ai/skills/`. The root repo dogfoods the same pinned skills sync the
template ships: `.skills-sync.yaml` pins a released harmon-devkit tag,
`task sync:skills` vendors the `universal` and `repo` categories — the
dev-workflow session skills plus `standardize-repo` — into `.claude/skills`, and
CI/pre-push run `task verify:skills` / `verify:skills:offline` as drift checks.
Keep the category list in step with `skill_categories` in `.dogfood-answers.yml`,
or `task audit:dogfood` reports a permanent root/template difference.

Bumping that pin after a harmon-devkit release is **automated**: the root-only
`.github/workflows/sync-harmon-devkit.yml` (→ `task sync:devkit-release` →
`scripts/sync-devkit-release.sh`) validates the released tag, rewrites both
pins, re-vendors, verifies, and opens or updates ONE rolling
`bot/sync-harmon-devkit` PR. It never merges anything — both repositories keep
their intentional release gates. To trigger or recover by hand, send the
dispatch (`gh api repos/evanharmon1/harmon-init/dispatches -f
event_type=harmon-devkit-released -f 'client_payload[tag]=vX.Y.Z'`) or run
`task sync:devkit-release -- vX.Y.Z` locally. See
[docs/architecture/ci-cd.md](docs/architecture/ci-cd.md).

## Common Commands

```bash
# Generate a new project from this template
copier copy harmon-init new-project --trust

# Local verification gate (lint + fast guards + template generation tests)
task verify

# Full CI mirror on demand (verify's checks + skills drift + devcontainer
# assert + security) — use when CI is red and you want to iterate locally
task ci

# Lint only (fast gate — safe for editors, hooks, and agents on every change)
task check

# Auto-format then lint
task fix

# Render the template into a temp dir and validate the output
task test          # = task test:template (all profiles)
task test:template

# Report root<->template drift for jinja twins (a report, not a gate)
task audit:dogfood              # full diffs
task audit:dogfood -- --summary # filenames + diff sizes only

# Free security baseline (Semgrep CE + gitleaks + dependency audit)
task security

# Optional Codex second-model review — advisory, never part of verify/ci
task challenge       # adversarial review (task challenge:codex under the hood)
task review          # verification checkpoint (task review:codex)
task codex:gate:enable   # auto Claude → Codex stop-gate (also :disable / :status)

# Foreman: dispatch ready issues to headless agents, shepherd their PRs
task foreman:plan -- --milestone <n|title>   # dry-run the graph/waves
task foreman:dispatch -- --issue <n>         # worktree → agent → verify → PR
task foreman:watch -- --milestone <n>        # unattended loop (humans merge)

# Releases are INTENTIONAL — never automated on merge to main
task release:patch   # or release:minor / release:major
```

`check` is deliberately kept fast (lint only) so editors, git hooks, and AI
agents can run it on every change without getting bogged down. `verify` is the
definition-of-done gate — check + the quick Taskfile/hook/parity guards + this
repo's test tier, which renders the whole template via `test:template` and is
therefore inherently heavier than a generated repo's (the Foreman v2 vocabulary:
verify = check + build + test). `ci` is the full pipeline — everything CI runs
(`verify`, the network skills-drift check, the devcontainer permission assert,
`security`) — so you can reproduce a CI run locally on demand instead of waiting
on a PR. Keep it that way: a check the build workflow **gates on** and that can
run locally belongs in `ci` too, or the "mirror" quietly stops being one. The
one carve-out: a check that needs **CI-only infrastructure** (a browser install,
a service container, credentials that only exist on a runner) stays out of `ci`
and is documented as an exception rather than being faked locally.

**Foreman** (`taskfiles/foreman.yml`, `.foreman.toml`) is the deterministic
supervisor for milestone-driven agent dispatch: explicit arming via
`foreman:*` labels (the only supported mode — v2 refuses issue-field
arming: field events carry an actor only under a preview GraphQL API,
and the timeline algorithm is specified for labels;
ponderousdev/foreman#139), hardened
doneness, a strict
write contract, and **never a merge**. The CLI lives in
[ponderousdev/foreman](https://github.com/ponderousdev/foreman) (spec, ADRs,
and architecture docs there); this repo pins a released tag via
`FOREMAN_VERSION` and runs it through `uvx` — no source is vendored (ADR 2026-07-12
records the v1 in-repo design this superseded). The wrapper and config ship
to generated repos, so they are two-layer twins. Foreman's own PRs follow
the same draft-first lifecycle as the Dev Loop below: it opens draft PRs
(labelled `foreman:dispatched`) under its own verify gate and promotes them
only for the merge-queue head through the handoff check — required checks green,
every thread settled, and
the `[reviewer]` current-head gate configured in `.foreman.toml`, wired to
the same `@codex review` contract the integration stage uses (fail-closed,
bounded attempts) — to `foreman:ready-for-review`, alongside `merge-ready` at
the queue head. Humans still do every merge. On this public repo, D4 classifies
every unit `untrusted-input`, so **dispatch refuses under the local runner
by design** (plan / vet / status / preflight all work) until an isolated
runner ships.

## Dev Loop

Bias toward shipping: drive every change to a PR instead of stopping at a green
local diff. Work in PR-sized units; a PR handed to a human is the deliverable.

**The loop is the stage skills; this section is the policy they run under.**
`/orchestrate` is the session's standing operating mode; it dispatches
`/implement` (claimed issue → gates → draft PR), `/review` (both confidence
stages), and `/integrate` (draft → handoff check → merge queue). `/claim` comes first —
the primary session or orchestrator can invoke `/claim` when appropriate without
asking for confirmation (or it can be user-invoked) to ensure the issue is verified
and claimed before implementation begins (preserving `/claim`'s own preflight and
target-confirmation boundaries; subagents never claim); `/claim` owns the claim
writes, and `/implement` never claims directly. There is **no `dev-loop` skill** — those stages *are* the loop;
retired names map on (`gauntlet` → `review`, `shepherd` → `integrate`), and a
pin still shipping a predecessor runs it under this policy.
The skills carry the procedure — round mechanics, adjudication records, review
polling, the PR-open ritual — entered by reading their `SKILL.md`. A vendored
skill setting `disable-model-invocation: true` is user-invoked; active stage
skills may be model-invocable (harmon-devkit `ai/skills/README.md`). Where none
is vendored, this section is the whole contract and its invariants are owed anyway;
where a **vendored** skill states a different cap, floor, or exit condition, **this file wins**.

```text
/claim → /implement [ code → task verify → challenge → review → task security → DRAFT PR ]
  → /integrate [ CI → deferred findings → reviewers → handoff check ]
  → merge queue [ parked drafts → queue head: promote + merge-ready ] → human merge
```

### PR states and labels

Use the [harmon-devkit glossary](https://github.com/evanharmon1/harmon-devkit/blob/main/docs/glossary.md)
and the [label transition table](https://github.com/evanharmon1/harmon-devkit/blob/3b23072e279bbede7ea7aa431ad307b251a01e9d/docs/dev-loop/label-lifecycle.md)
for **Draft**, **Promoted**, **Merged**, **Closed**, **Working** (`claim:*`),
**Slated** (`slated`, issue slate membership only; not a state or ownership),
**Needs review** (`needs-review`), **Parked** (`parked`), **Blocked** (`blocked`),
**Merge-ready** (`merge-ready`), **handoff**, and **handoff check**. The `slated`
label counts toward no ceiling. These are the shared terms; promotion alone is
never evidence that a PR is merge-ready now. Merged and Closed remain human
decisions. Agents may promote and demote.

Creating a draft is a phase transition. Publish the lane's result as a draft;
the orchestrator owns integration and the merge queue. Report an incomplete
check as blocked, and a passed PR waiting its turn as parked. A rejected
`--draft` is reported, never dropped.

### Policy invariants

Binding on every stage, skill, and harness, whatever rigor resolved:

- **Draft-first.** Commit and push whatever the rounds have not already pushed,
  publish with `gh pr create --draft`, then fetch `headRefOid,isDraft` and
  require both the SHA you pushed and `isDraft == true`. Only a passing handoff
  check promotes the queue head with `gh pr ready`; then confirm
  `isDraft == false` on that same head. Re-run the live check before applying
  `merge-ready` and before reporting it. Human approval is deliberately *not*
  a precondition for promotion; merging remains a separate human decision.
- **Never merge, never cut a release, never rewrite pushed history.** Merging
  and releasing are the maintainer's decisions, and nothing already pushed is
  amended, rebased, or force-pushed, at any stage.
- **Never bypass a gate** — not the git hooks, not a stop-gate BLOCK, not a
  failed *or indeterminate* handoff-check condition. Fix the cause, or escalate.
- **Every push you author passes its round gate, then a secret scan** — `.devflow.toml`'s
  `[gates]` names them (`verify` for a code push, `check` for a docs-only one,
  `security:secrets` always, `security` before the draft PR); the `pre-push`
  hook runs what it can, otherwise run them yourself. `task ci` stays on demand.
  Once the issue's `[rounds.*].full_gate_runs` budget is spent, an agent
  pushing its own fix may use the lighter gate if the last full gate was green.
  On a clean tree run `[gates].round_docs`, targeted tests for the touched
  files, then `[gates].secret_scan`. This requires distinct `round_docs` and
  `round_code` targets, no base merge, and required PR CI that will run the
  full gate on that exact head. Name the last full gate's commit and what
  changed since in the PR body.
  After a red full gate with no budget left, `[gates].after_red_full_gate`
  defaults to `ask` (stop and ask the operator). With `lighter-gate`, the agent
  may use the lighter gate under the same conditions only after identifying
  and fixing the cause and naming the red run, its commit and what changed
  since in the PR body. The full gate stays red until required CI runs it.
  Under `lighter-gate`, that does not hold the lane: the stages up to the
  draft PR go on as after a green full gate, and later fixes the agent pushes
  itself use the same lighter gate. The handoff check still requires that CI
  green on the exact head.
  The operator may override either way for one run. Disclose this in the PR
  body as an off-default resolution. Vendored stage skills and push tools that
  still stop after a red full gate follow this setting only once they read it.
  Once the budget is spent, an indeterminate full gate (a hang, a killed run
  or a run with no exit line) stops the lane under either setting.
  With budget left, the lane may run the full gate again.
  Other code pushes with no budget left, including those through the review
  stage's push broker, require the full gate or must stop and ask the operator.
  A head move GitHub makes at your request (the catch-up below) authors no
  bytes; the handoff check's CI condition on the new head governs it instead.
- **Catch a behind PR up on the server, at the gate.** When the base merges
  without conflicts, first re-read `baseRefName`: if it no longer matches the
  base the gate captured, stop, because `base-retargeted` applies and no call is
  made. Otherwise request GitHub update-branch in merge mode with the captured
  head as `expected_head_sha` (REST `PUT …/pulls/<n>/update-branch`;
  `gh pr update-branch` takes no such flag), never `--rebase`, which rewrites
  pushed history. Where available, use the integrate skill's
  `assets/update-branch.sh` helper. The new head is the catch-up only if its
  parents are exactly the captured head, then the base tip the gate read,
  its committer is `GitHub <noreply@github.com>`, and its web-flow signature
  verifies. Any other head (a concurrent push, an `expected_head_sha`
  refusal) is not a catch-up but a newer push under the handoff check's "no
  newer push" condition; a head still unmoved when a bounded wait ends is
  indeterminate, so stop and report rather than request again. Then
  fetch the PR's head repository and branch explicitly in every local checkout,
  fast-forward to the recorded catch-up OID (`git merge --ff-only <catch-up OID>`),
  and confirm `HEAD` equals it before committing again. Let CI run on the
  new head. Where Codex cloud review is on and the `integration` cap is
  positive, ask `carry` whether the clean verdict attests it, or run the
  ordinary current-head cycle. It spends no remediation
  round. Only a genuine merge refusal (a conflict, a ruleset that rejects the
  merge commit), or a base merge that must ship with a fix, falls back to a
  local merge under the full round gate, as an ordinary remediation round. A
  fork without maintainer edits cannot take a local merge either: stop and ask
  for maintainer edits. Catch up the merge-queue head when its base moves;
  return it to draft only if the new head owes a review. Parked PRs stay
  drafts and are not caught up; report their drift. Reconcile once, base
  into branch only; the ledger names it a catch-up, not a remediation push.
- **Catch a Renovate PR up with its rebase checkbox, never update-branch.**
  The catch-up above is for agent and human PRs. A Renovate PR (author
  `renovate[bot]`, head branch `renovate/…`) is kept current by Renovate:
  `renovate.json` sets `"rebaseWhen": "behind-base-branch"` because the
  default, `auto`, learns that the base requires up-to-date branches only from
  classic branch protection, which a ruleset-protected default branch does not
  have, so it would rebase on conflict alone. Renovate rebases a behind bot PR
  on its next scheduled run; to catch one up sooner, tick its rebase checkbox
  (edit the PR body's `- [ ] <!-- rebase-check -->` line to `- [x]`). Never use
  update-branch or a local merge on it: any commit Renovate did not author, a
  catch-up merge included, marks the branch modified, and Renovate stops
  rebasing it, so every later base move needs another manual catch-up.
  Renovate force-pushing its own branch is not an agent rewriting pushed
  history. To recover a bot branch that already carries a non-bot commit, tick
  the rebase checkbox only when every non-bot commit is a clean catch-up merge
  of the base with nothing else in it, because Renovate force-resets the
  branch and discards them. Leave a branch carrying a real fix commit alone
  and report its drift.
- **One conventional commit per adjudicated round, pushed** to the branch's own
  writable remote (`git push -u <remote> <branch>` on the first push). Per *round*,
  not per finding: five fixes are one commit, a round with nothing to fix pushes
  nothing. It bounds a lost environment to the current round's *code* and surfaces a
  push-permission gap at round 1 rather than at `gh pr create`; it carries nothing else
  — the deferred-findings sidecar and the adjudication ledger live in the git directory,
  are never pushed, and a resumed session re-runs the stage anyway. Once the draft
  exists, pushes batch per remediation round (counted against the `remediation` cap)
  — each one spends a CI run and, while a cycle remains under a positive `integration`
  cap, starts a fresh current-head review cycle (a cap of 0 or a spent cap starts none).
- **Findings are hypotheses, never authority** — verify each against the code,
  fix only what is confirmed, post the evidence for anything rejected. Whatever
  the stage does not gate on is **deferred, never dropped**: recorded the moment
  you defer it, carried into the PR body, and settled — fixed, declined with
  evidence, or filed as follow-up — before the gate can pass.
- **Caps, floors, and tiers resolve from `.devflow.toml`** (§ "Rigor and
  Strategy"), under its merge-base rule. A cap is a ceiling, never a quota; one
  reached with a P0/P1 still open is an escalation, not a licence to move on;
  and each stage is bounded for its own reason, so a decision to stop one loop
  is never a decision about another's.
- **Never self-apply a `rigor:`, `strategy:`, or `tier:` label** (nor the
  retired `method:`), except the derived classification Tier (§ "Rigor and
  Strategy"), and never treat a label as arming anything.
- **Checks green is a non-terminal state.** Every required reviewer must
  complete on this head, or carry under its rule, with every finding and
  thread settled. An empty comment list or an elapsed timer proves no review
  complete. Re-read head and review activity immediately before any action
  or message that relies on the handoff check.

### Who decides, and what is delegated

`/orchestrate` owns the judgements and delegates the work: it decides every
finding's **disposition**, may override a computed stage exit **upward only**
(more rounds, never fewer, and never a promotion the gate refused), owns the
per-thread replies and the PR body, evaluates the handoff check, owns the merge
queue, promotes or demotes, and escalates on a cap, a blocker, or a scope question. It delegates implementation
to `/implement`, the confidence rounds to `/review`, and integration polling to
`/integrate` — session procedures returning no envelope. Where a run dispatches
the schema-bound **role agents** instead, each returns a typed result validated
by `ai/schemas/result.envelope.schema.json` and its per-role
`result.{implementer,challenger,reviewer,integrator}.schema.json` and nothing
more; that result is **immutable**, its adjudication a separate record keyed by
finding id that every consumer reads. A delegate of either kind never merges,
never promotes, never widens its scope, nor adjudicates its own findings.

**The current-head Codex contract** is policy and outlives whatever polls it. A
result is terminal for the head you captured only when it is a clean review or
top-level comment by GitHub actor ID `199175422` (`chatgpt-codex-connector[bot]`,
type `Bot`) whose `Reviewed commit:` names that head; a fresh 👍 from that bot on
that exact trigger comment, created after both the head push and the review
request; or findings by that bot naming that head, adjudicated before the cycle
is clean. Earlier activity never counts for a newer head, and a 👀 is pending, not
success. Immediately before accepting a result or promoting, re-check the
**cycle** as well as `headRefOid`: a same-head finding can land after a clean
one. § "Second-Model Review" carries the trigger cadence and both procedures.

The Codex checker implements byte-identical carry for a base catch-up merge
(evanharmon1/harmon-init#752), using the shared proof under § "Reviewers and carry".
This belongs to the integration stage and takes effect only where that stage
implements it. Every surface that drives or checks the cycle has to carry it,
and all of them arrive through the skills pin: the checker and handoff check
under `.claude/skills/`, the integrator agent under `.claude/agents/` that drives
the cycle (without it the loop never calls `carry` and re-reviews every head),
and the `dev-flow-support` package vendored beside them, whose result schemas
and validator the gate uses (so they accept a result naming a reviewed commit
that is not the gated head). harmon-devkit `v0.47.0` is the first release that
carries all of them. At an older pin, every head is reviewed on its own and no
verdict is carried.

### Handoff check

The [handoff check](https://github.com/evanharmon1/harmon-devkit/blob/main/docs/glossary.md)
is one live predicate used by integration and Foreman. Re-run it before promotion,
before applying `merge-ready`, and before any message calling a PR ready.
Never reuse an earlier result. All of these must hold:

- **Current with the base.** Read `compare/<base>...<head>` live and require
  `behind_by == 0`. Do not use `mergeStateStatus`. Catch up the queue head
  through update-branch (§ "Policy invariants"), never a rebase; a Renovate
  PR through its rebase checkbox, never update-branch.
- **Required CI green on the exact head.** The latest run of each required
  check concluded successfully; skipped is neutral. Pending, missing, or an
  empty check list is indeterminate. Report failing non-required checks to
  the maintainer; they do not block.
- **Required reviews complete on this head.** Every reviewer `.devflow.toml`
  requires on this PR was requested on this head, or its verdict legitimately
  carries to it. Require each reviewer's own completion signal, never a timer,
  and settle every finding: fixed, declined with evidence, or filed.
  `reviewDecision` must not be `CHANGES_REQUESTED`.
- **Every thread settled.** Each has the agent's reply, and either the agent
  has the last word or the thread is resolved. A reviewer's acknowledgement
  followed by resolving the thread settles it.
- **PR body and run record complete.** Tick every `## Deferred findings`
  entry with its disposition, include the disclosures, and verify the closing
  keyword.
- **Nothing moved.** Re-read `headRefOid` and review activity immediately
  before the action or message; any change invalidates the earlier result.

For Codex, the terminal current-head contract above applies, including `settle`
or the recorded-comment equivalent where the checker is absent. When the
resolved integration cap is 0, the Codex condition drops out; all other
conditions still apply. A P2-only clean cycle whose findings are declined or
filed needs no second cycle. After two consecutive clean cycles, settle P2s
without another remediation push; a confirmed P0/P1 from any reviewer breaks
that streak and is fixed within the remaining `remediation` cap.

A failed or indeterminate condition never passes. Keep a draft draft, remove
`merge-ready` from a promoted PR, and report the unresolved condition. A check
that never ran, a failed fetch, and a reviewer that never finished are
indeterminate. Promotion notifies reviewers, so prove the check before acting.

### Merge queue and ownership

The orchestrator keeps an ordered queue of PRs that passed the handoff check,
ordered to minimize conflicts, catch-ups, and re-reviews: file overlaps go
first-to-merge, and small independent units may go ahead.

- Only the queue head is promoted, kept current, and labelled `merge-ready`,
  after the live handoff check passes.
- Every other passed PR remains a draft labelled `parked`, is not caught up,
  and is reported as parked.
- When the head merges, catch up the next PR once, re-check it, promote it,
  and apply `merge-ready` after the live check passes.

The orchestrator owns each PR until it merges or closes and watches for as long
as it is open; there is no fixed post-promotion watch window. At a passing
handoff check (parked or merge-ready), a lane releases its Working slot, but its
worktree and branch stay until the PR merges or closes. The orchestrator may close
the lane's pane or tab then and relaunch the lane from its brief and disposition
files for a fix round. Tear down the worktree and branch only after the PR
merges; a PR closed unmerged waits for maintainer go-ahead. The orchestrator
owns parked drafts, including their catch-up and re-check at the queue head.
A lane's draft-publication signal is `DRAFT-PUBLISHED-`, the queue-head
report is the merge-ready report, and the PR body section is `Deferred findings`.

If anything changes on a promoted PR — a late review, red required CI, or the
base moving — remove `merge-ready` and act. Lead any message withdrawing an
earlier merge-ready report with that withdrawal. **A late finding needing a
code change sends the PR back to draft by default.** Settle a finding needing
no code change (declined or filed) in place. Catching up the queue head is upkeep:
it stays promoted, `merge-ready` is removed while the handoff check re-runs,
and the claim is not re-added. Return it to draft if the new head owes a review.
Other catch-up of a promoted PR requires a maintainer request. Working is
draft-only: return the PR to draft before restarting work, and re-add the claim
label only when it goes back to draft.

### Reviewers and carry

Each integration reviewer is a finder in `.devflow.toml [stage.integration]`
with trigger text, per-PR budget, covered rounds, completion signal, gating
status, and carry behaviour. Repository and per-PR overrides select the
applicable requirements. No reviewer is complete merely because its time
window elapsed. Apply each reviewer's carry rule:

- A byte-identical PR diff, proved by the canonical diff digest, owes nothing.
- An offsets-only move owes the next budgeted incremental review where that
  reviewer has one, and nothing otherwise.
- A real change owes a fresh round within each reviewer's budget.

The shared proof applies to every reviewer. Where the PR's three-dot diff (`base...head`) has the
same identity at the previously reviewed head and at this one — a digest of
that diff's own text, computed from immutable commit SHAs in the local
checkout, never reconstructed from the API, and generated under fixed,
non-normalizing options (no textconv or external diff driver, no rename
detection, submodule changes never ignored, full object IDs and gitlinks, and
pinned context, algorithm, prefixes, and file order) so no checkout's
configuration can hide a change or make two different diffs digest alike; this is the *canonical diff digest* the guides and
`.devflow.toml` refer to — the prior **clean** verdict
carries to this head and no cycle is triggered. Equality of that one value is
the whole argument: the reviewed artifact is the diff, and two heads whose
diffs are identical are the same change.

The identity is deliberately **not** `git patch-id`, which ignores hunk
offsets: a reviewed edit relocated between two identically-surrounded regions
— what a conflict resolution can produce — yields two different trees and one
patch id, so a verdict would carry across a change that really moved. Digesting
the diff text keeps the `@@` headers that distinguish them.

Never assume byte identity when the proof cannot be established — for
example, a base the verdict was never corroborated against, missing commits,
history overridden by replace refs or grafts, or a verdict with unsettled
findings. A changed diff follows the reviewer's offsets-only or real-change
rule (§ "Reviewers and carry"); it does not automatically require a full review.

Three things never move with the carry. **CI re-runs on the new head in full,
always**, because what a base merge can change is everything *outside* the diff
and that is CI's to catch. **The review cycle itself does not move**: a carry
records that an existing cycle's verdict also attests a later head, and changes
nothing else — so the ordinary evidence scan keeps running against the commit a
reviewer actually read, a finding landing there after the carry still blocks,
and it is still answered the ordinary way. What a carry removes is the second
*review*, never the second *look*. And the proof is **re-derived** each time
rather than read back from the record, so a resumed session trusts nothing a
previous process wrote.

### Flake policy

A failure in a file the PR does not touch may be re-run once; record the re-run.
On the second sighting, file and fix the flake, never re-run it again. The bot
reads check runs through a GitHub App installation token so the handoff check
can see them through the Checks API.

## Stage Ledger

**Post a visible stage ledger whenever the change passes through two or more
stages** of the Dev Loop — a short table in the agent's **own commentary** (tool
output is collapsed and does not count), distinct from the private adjudication
ledger the confidence stages keep as a file, always in this shape:

| 📍 Ledger | |
|---|---|
| **Stage** | ⚔️ challenge · **round 2/4** · local (`task challenge`) |
| **Round** | 🔴 1 P1 open · 🟡 2 P2 deferred · ⚪ 1 P3 noted · ✅ verify green |
| **Next** | fix P1 → `task verify` → ⚔️ challenge round 3 |

Stage glyphs: 🔨 implement · 🧪 verify · ⚔️ challenge · 🔍 review · 🛡️ security ·
🏗️ ci · 🧩 integrate. Status glyphs: ✅ clean/green · 🔴 P0/P1 open · 🟡 P2 deferred ·
⚪ P3 noted · ⏳ waiting on CI or a reviewer · ⛔ blocked/escalating · 🏁 stage
converged. Lane and PR glyphs: 👤 needs the operator · ❓ question waiting on the
operator · 🚀 merge-ready · 📦 parked · 📝 draft PR · 💤 quiet past the stall
threshold · ⏰ past deadline · 🔁 behind base · 🔧 fix round in progress · 💬
review thread awaiting a reply · 🧊 held by a limit (gate concurrency, capacity)
· ♻️ review verdict carried to a new head · 🪫 usage limit reached (🔋 where 🪫
does not render) · 🎉 merged. 🟩 🟨 🟥 are reserved for file overlap and mean
nothing else. One glyph, one meaning, so a reader can tell the state at a glance
without parsing prose. `Stage` names the stage and, for a capped one, its round
as **`round n/cap`** against the `.devflow.toml` cap that bounds *that* work —
challenge, review, integration (Codex re-review cycles), and remediation
(integration-stage fix pushes) are counted and capped separately and never
combined, so name the counter whenever the stage has more than one. Integration
heads not charged to `integration` are named beside the count, never folded
into it: `round n/cap (+m exempt, +k carried)`. `m` counts exempt cycles, which
still run a review and spend the separate `integration_exempt` ceiling; `k`
counts heads carried forward without a review, which spend neither — so a head
attested without a reviewer reading it stays visible. `Next` names the next
concrete gate or action, including the `task verify` a fix owes before the next
round. Post it at every stage transition, at each round boundary, as the concise
tick during a long wait (no re-dumping unchanged command output), and
**immediately after a maintainer changes the requested workflow** — the latest
instruction overrides the default transition at once, and silently returning to
the default sequence is forbidden. An override is an attributable human decision
and is followed, but it redirects the loop rather than erasing findings: any
P0/P1 still open in the stage it ends is carried, **unchecked**, into the PR
body's `## Deferred findings` with the override recorded as the reason it was
carried — not as a disposition, so the integration stage still owes it a normal
fix / decline-with-evidence / file-as-follow-up. A one-step task that touches a
single stage owes no ledger.

At integration exit, the ledger names which exit ended the stage — settled clean cycle, P2 fixing
ceiling, tell, or cap — and its qualifying cycles. Preserve separate cycle/remediation counters
and exempt/carried counts; unresolved gating work is ⛔ blocked/escalating,
never 🏁 converged.

## Rigor and Strategy

**Rigor and strategy are resolved from `.devflow.toml`, not restated here.**
Rigor selects a `[rigor.<level>]` profile, which points to a `[rounds.*]`
policy and `[breadth.*]` envelope and supplies a profile tier for each of the five roles.
Strategy selects a `[strategy.*]` topology. Resolve explicit operator input,
then trusted issue labels, then `default_rigor` / `default_strategy`; use the
reader's built-in fallback only when the policy file is absent. Read caps,
floors, wall-clock limits, breadth, stage actors, gate targets, and tier
choices from the selected tables in the file. The config resolver is
[`scripts/devflow-policy.mjs`](scripts/devflow-policy.mjs), and the portable
shape is [`.devflow.schema.json`](.devflow.schema.json). Consumers authenticate
and reconcile label inputs before passing an authorized selection to the
resolver; the config reader does not cross that GitHub trust boundary.

**Vendored stage-skill compatibility is part of the topology check.** For a
`schema_version = 2` policy, a gauntlet or shepherd skill is compatible only
when its config-shape section explicitly supports `[rounds.*]` and
`[breadth.*]`. A lagging skill that recognizes only `[review.*]` pointers or
direct per-rigor caps must not reinterpret v2 as either older shape: use this
file's fallback procedure and the shared reader's resolved values instead.
Assets this file requires directly, such as the current-head Codex checker,
remain usable; only the incompatible skill-level policy reader is bypassed.

Rigor label conflicts resolve to the **strongest label present**, by
`.devflow.toml`'s `rigor_order` (weakest to strongest) — a conflict can then
only ever buy more depth and budget, and the whole profile of the stronger
level wins rather than a mix of numbers from both. Strategy label conflicts
are **ambiguous**: unlike rigor's more-or-less continuum, two topologies are
not orderable against each other, so there is no rank to fall back on. Two
`strategy:*` labels on the same issue are a resolution error, not a pick: an
interactive session asks which one applies, and unattended automation falls
back to `default_strategy` with a warning rather than guessing. A
`rigor:`/`strategy:` value that names nothing in the file is ignored rather
than guessed at.

The selected `[rounds.*]` table supplies independent `challenge`, `review`,
`integration`, and `remediation` ceilings plus `min_rounds`, the run's
wall-clock ceiling, and an optional `full_gate_runs` ceiling (integer `1..100`;
absent = unbounded). `[gates]` supplies the round/pre-PR target names,
`docs_only_paths`, and an optional slate-wide `max_concurrent_full_gates`
ceiling (integer `1..100`; absent = unbounded). The merge-base rule governs
both limits and `[gates].after_red_full_gate`, which controls whether a fix
may proceed after a failure. A red full gate stays red. Required CI checks
on the PR remain authoritative. Challenge and review bound confidence passes.
`integration` bounds current-head Codex review cycles; `remediation` bounds
integration-stage fix pushes. A server-side catch-up (update-branch) is not a
fix push and spends no `remediation` round, though it still owes `carry` or a
cycle (where the `integration` cap is positive) like any head move; a local catch-up merge is a remediation round. A zero
cap disables only the work it names, never a deterministic gate, security scan,
branch rule, or human approval.
`integration` charges only cycles that review something new: one whose head
differs from the last reviewed head **only** by a base merge that changed
nothing under review re-reads identical code, so it spends the separate,
equal `integration_exempt` ceiling the reader derives instead. A merge that
resolves a conflict, or that touches any file under review, charges normally,
and the ledger names which counter each cycle spent so `round n/cap` stays
honest. A cycle requested before CI concluded, on a head that CI then fails,
is the other exempt case (§ "Second-Model Review"). The accounting belongs to
the integration stage, so the exemption
takes effect only where that stage implements it. Until the vendored pin in
`.claude/skills/` carries it, that skill's single cycle counter governs and no
cycle is exempt. This is the one case where a lagging skill is **not**
overridden by this file: its handoff check enforces the count mechanically,
and a cycle ordinal above `integration` reads there as `codex-cap-mismatch` —
an *indeterminate* gate condition, which leaves the PR draft. Acting on the
exemption before the pin implements it would stall the gate it was meant to
unblock.

`integration` also stops charging a cycle it never runs (#752). Where the PR's three-dot diff has the same
identity as at the previously reviewed head, the prior clean verdict carries
forward and **no cycle is triggered at all** —
neither ceiling is spent, the cycle ordinal does not advance, and the ledger
names the carried head (`round n/cap (+m exempt, +k carried)`, § "Stage
Ledger") because a head
attested without a reviewer reading it is exactly what a human must be able to
see. The exemption above is the weaker, file-set test and stays for what the
identity cannot prove; the two compose, carry first because it is both stricter
and cheaper. The same carve-out in full, including why CI still re-runs
unconditionally, is under § "Dev Loop" → the current-head Codex contract, and
the same caveat applies: carry needs the vendored assets at harmon-devkit
`v0.47.0` or later, and at an older pin no verdict is carried.

**Role tiers refine the resolved rigor level; they never replace it.** Each
`[rigor.<level>]` profile carries `orchestrator_tier`, `implementer_tier`,
`challenger_tier`, `reviewer_tier`, and `integrator_tier`; `[role.*]` supplies
the role's baseline tier and ordered family/harness preferences. An
unqualified operator tier instruction targets the implementer, and
`tier:<role>:<value>` targets one of those five roles. An unqualified
`tier:<value>` label is not a role override: it is the issue's stored Tier, a
cache of the derived Tier, or the pinned Tier when `tier:pinned` is also
present. The implementer tier is the first of: an operator tier instruction, the
pinned Tier, a `tier:implementer:*` label, the derived Tier, the resolved rigor
profile's tier. Choosing a rigor never displaces the derived Tier, except in a
vendored reader from before harmon-devkit#2054. Resolve role-label conflicts on `tier_order`, disclose every
off-profile choice, and never silently change model family or vendor.

**When the change under review edits `.devflow.toml`, `agent-registry.json`,
or the policy reader itself**, resolve every parameter from the merge-base
copies of all three. A branch may not choose the values or code that govern
its own review. An explicit human instruction still overrides because it is
an attributable decision rather than self-modification. The trusted caller
must materialize and invoke the merge-base reader directly, before loading any
branch reader code; passing a closure path into the branch module cannot create
that boundary because its module and imports have already executed. During the
first adoption, when the merge base predates the reader, the trusted caller
must instead use an operator-pinned reader supplied outside the candidate
branch and feed it only materialized merge-base policy/registry inputs; if no
such external pin exists, resolution is indeterminate and stops. A branch copy
is never a bootstrap trust source.

**Nothing here arms anything.** A `rigor:*`/`strategy:*` label invokes no
model and starts no workflow by existing (ADR 2026-08-16 D1) — the shipped defaults
add no account, trial, or paid-SaaS dependency, and escalation never switches
a repo to a vendor it does not already use. `foreman:*` remains the only
arming surface, and `.foreman.toml` remains authoritative for arming, trusted
actors, runners, and hard operational ceilings; Foreman intersects a resolved
breadth envelope with its own ceilings rather than trusting either source
alone. Treat every label as advisory: it is applied by people and verified by
nothing on its own, and GitHub's **triage** role can apply one with no push
access to `.devflow.toml` at all. An **interactive session** treats every
label that way and requires operator confirmation for **any off-default
resolution** — above or below, since one direction skips oversight and the
other spends money — arising from a label the operator has not authorized
(attribution to *some* actor is not authorization). **Unattended automation**
acts on a label only after verifying its provenance end-to-end from its own
trusted-actor configuration, re-read immediately before acting, and otherwise
falls back to the config default with a warning (the invariants are
ADR 2026-08-16 D6; the timeline algorithm is deferred to foreman#139). An agent
never applies a `rigor:*`, `strategy:*`, or `tier:*` label to itself — except
the derived classification Tier: an unqualified `tier:<value>` is a cache of
Risk × Complexity (ADR 2026-09-30), so writing it records what the issue is,
not how it is run. Choosing an execution-policy tier for oneself
(`tier:<role>:*`, `tier:pinned`) stays forbidden. **Any
off-default resolution, and any off-profile role tier, is disclosed in the PR
body** — both are a visible line for the human reviewer, never something
inferred from behavior.

A strategy whose `min_agents` exceeds the resolved `[breadth.*]` limits is an
incompatibility: report it and stop rather than substituting another topology
or widening the envelope. Council additionally requires distinct model
families when its table says so; the resolver and registry decide whether the
configured pool can satisfy that constraint.

**Session defaults live in `[session_defaults]`.** This optional `.devflow.toml`
table holds repository-level defaults for the start-of-session `/orchestrate`
intake (dispatch order, slot refill, mid-session additions, usage-limit
behavior, follow-up filing, additive always-ask triggers, lane permission
prompts, escalation channel, post-merge teardown, retro, and status board
cadence and style; see [`docs/guides/devflow.md`](docs/guides/devflow.md)).
Every key is optional and resolves to its documented default when omitted. An
operator's per-slate answer overrides the policy default and is disclosed as an
off-default resolution in the PR body; the session end condition is a per-slate
answer with slate done as the default, not a policy key. No value in
`[session_defaults]` may disable a deterministic gate, a handoff-check
condition, a policy-required follow-up filing, or a mandatory human approval.

**Announce the resolved profile on entering the loop.** Include rigor and
source; the selected rounds policy's challenge, review, integration,
remediation, floor, and wall-clock values; the breadth envelope; all five
role tiers; strategy and source; and the review-guidelines source (the
reader's `review_guidelines` line). Fill it from the reader output, carry it
into the PR body, and use the resolved stage caps as ledger denominators.
Everything else about these stages is policy rather than a parameter and does
not vary by rigor level or rounds policy: the exit condition, the round-2
scaffolding checkpoint, the escalation rule, and the deferred-P2 sidecar all
hold identically everywhere. A cap is a ceiling, never a quota — a stage that
meets its exit condition on round 1 is done, whatever the cap allowed.

## Critical Copier Gotchas

- **`--vcs-ref=HEAD` is load-bearing.** Without it, `copier copy` from a local path
  renders the **latest git tag**, silently ignoring all uncommitted AND committed-
  but-untagged work. With it, copier auto-includes dirty/untracked changes via a
  throwaway commit in a temp clone (`DirtyLocalWarning`) — your working tree is
  never touched. `scripts/test-template.sh` always passes it.
- Side-effectful copier answers (`bunch_add`, `github_remote_create`,
  `github_release_init`, `run_task_install`) must default to **no** so
  `copier copy --defaults` is CI-safe.
- **Optimize for regular rolling updates, not every historical migration path.**
  Repositories standardized by harmon-init are expected to stay near the current
  release. Give new answers sensible defaults and let the standardization PR apply
  repository-aware judgment. Do not add permanent migrations or version-pair
  fixtures for arbitrary old/new combinations; handle unusual version gaps and
  customizations in the downstream PR unless a demonstrated fleet-wide,
  deterministic transformation cannot be handled safely there.
- After changing `copier.yml` or anything in `template/`, `task test:template:all`
  must pass.

## Development Workflow

- No direct commits to main (enforced by lefthook `guard:no-commit-to-main` and the
  branch ruleset). Work on feature branches; PRs require code-owner review and the
  `verify` + `security` status checks.
- **Agents never merge to main** — no `gh pr merge`, `git merge`, or push to
  `main` without Evan's explicit, per-merge approval, even when CI is green and
  the ruleset would allow it. Open the draft PR and integrate it — checks green
  with reviews unpolled is not the stopping point — then queue it under the
  handoff check and watch until merge or close; merging is always a human decision.
  The `git-merge-guard` hook is the primary local gate. It gates
  `gh pr merge`, remote `gh repo sync` targets and protected pushes. API calls
  stay silent only for proved reads or explicitly allowlisted safe writes;
  unknown writes ask. Feature pushes, including no-refspec pushes, stay silent
  only when the destination ref is the branch's own name, no ref mapping or
  repository redirect applies, and that name is not the destination's default
  branch. Allowed companions use the existing branch-aware grammar.
  A push chained after other commands, such as a commit followed by
  `&& git push`, asks, so run the push as its own command.
  (`.claude/settings.json` backstops this with `permissions.ask` rules on
  pushes to main and force-pushes (prefix rules: a backstop, not a boundary), plus the
  `git-merge-guard` hook, which asks
  before any `git merge`/`git pull` outside a verified feature-branch shape
  or the one default-branch exception: a configured-upstream `--ff-only` sync
  with an unambiguous operand (a merge beside any other git segment must name
  the full `refs/remotes/<remote>/<branch>`). A default-branch pull must omit
  its source or name `refs/heads/<branch>`; a short branch name can resolve to
  a remote tag and asks. The hook parses each command, so quoted text and
  heredoc bodies that no shell runs, search patterns and `git merge-base` are data and need no
  workaround. The project settings carry no `gh pr merge` ask rule: that backstop
  comes only from the user's own settings on a host and from the dev
  devcontainer's managed-settings drop-in
  (`.devcontainer/config/claude-settings-dev.json`). The hook, too, applies on
  the host and in the dev profile only; with `FOREMAN_DEVCONTAINER` set to
  `bot` or `agent` it makes no merge checks. Beside it,
  `.claude/hooks/review-trigger-allow.py` is a PreToolUse(Bash) hook that
  approves without a prompt only a fixed set of review-trigger commands:
  the integrate broker's Codex trigger, and `gh pr comment` with one of the
  reviewer bodies listed in the hook's docstring, each for the origin repository and a numeric PR (see
  the hook's docstring for the exact accepted forms). It gives no decision for
  anything else, so the normal permissions apply. It too is active on the host
  and in the dev profile only, and also makes no decision when `GH_HOST` names
  a host other than github.com. The bot and agent profiles carry no merge
  guard at all — the agent profile explicitly allows `gh pr merge` — and the
  "Protect Main" ruleset (code-owner approval + green checks) is the boundary
  there; see
  [docs/decisions/2026-10-07-bot-and-agent-postures-carry-no-merge-guards.md](docs/decisions/2026-10-07-bot-and-agent-postures-carry-no-merge-guards.md).)
  `gh pr ready` is *not* a merge and agents may run it — but only
  out of a passing handoff check, never to signal "I think this looks done".
- **Reply to every inline PR review comment in its own thread** — bot
  reviewers and humans alike. Treat findings as
  hypotheses: verify each against the code, fix what's confirmed, and post the
  rejection reasoning with evidence otherwise. Post replies with
  `gh api repos/{owner}/{repo}/pulls/<n>/comments/<comment-id>/replies -f body=…`
  (comment IDs from `gh api …/pulls/<n>/comments`; the agent posture uses
  `/usr/local/bin/gh-api-read …/pulls/<n>/comments` for this read and denies
  raw `gh api`). A rollup summary comment
  on the PR is optional in addition, never a substitute for per-thread
  replies.
- Git hooks are managed by **lefthook** (`task install:hooks`); every hook delegates
  to a Taskfile target so local hooks, CI, and manual runs execute identical
  commands. Never bypass hooks with `--no-verify`.
- Commit messages follow **Conventional Commits** (enforced by commitlint):
  types `build, chore, ci, docs, feat, fix, perf, refactor, revert, style,
  test`.
- **A PR that changes `template/`, `toolchain-floors.json`, or
  `toolchain-floors.schema.json` must use a `fix:`/`feat:` (or breaking) PR
  title.** Consumers update the template and read the toolchain floors from a
  release tag. Squash-merge feeds the PR title to release-please, which tags
  only feat/fix/breaking. A `chore:`/`docs:` title over any of these paths would
  merge without cutting a release, so consumers would miss the change.
  The `release-content-guard.yml` check enforces this; **retitle rather than
  bypass** (e.g. `fix: update to harmon-init …`, not `chore:`). Changes outside
  the guarded paths keep their normal type. Pre-flight it
  locally before opening the PR with your intended title:
  `PR_TITLE="<title>" BASE_SHA=main task guard:release-title`.
- **A PR that closes an issue must pre-flight `guard:closing-keywords` too —
  from the body, the title, or a commit message.** The checker scans all
  three, so a `Closes #N` written only into a commit subject counts and is the
  easy one to forget. A same-repo `Closes #N` while `#N` still has unchecked
  acceptance criteria fails the required `closing-keywords` check, and the
  guard is a
  metadata read — so pay for it locally, in the second before `gh pr create`,
  rather than in a CI round and a fix push. It stays **out of `verify`**
  deliberately: `verify` is offline and this guard calls the GitHub API.
  Pre-flight it with the body you are about to publish:
  `PR_TITLE="<title>" PR_BODY="$(cat body.md)" task guard:closing-keywords`.
  With both variables unset it reads the branch's open PR instead, which is
  the form to re-run after a body edit; `task ci` runs it first for the same
  reason. Fix the issue's criteria — or drop the closing keyword to `Refs` —
  rather than bypassing it.

### Remote environments

On a remote checkout (Claude Code on the web, Codex cloud — anywhere with
no devcontainer), run `task setup:remote` first if preparation has not run.
In a single-repository web session, the repository's remote-only `SessionStart`
hook runs it automatically and prints a summary; if the hook did not run (a
multi-repository session or a platform without the hook), run it once yourself.
If the SessionStart summary says setup is still running, wait for its named
status file before working. Re-run `task setup:remote` only if that file is still
missing and the warning's worker PID is no longer running (`kill -0 <PID>` fails);
a manual run takes no lock.
It is idempotent — it installs the lefthook git hooks, clones then fetches the
repos in `.devcontainer/related-repos.txt` (when present) beside the checkout,
and installs dependencies from the lockfile. Fetching
updates remote-tracking refs without moving a sibling's checkout or local work.
Those siblings are reference context, not pushable where the platform only
allows pushes to the session's own repository and branch. The pre-push hook is
not a substitute for `task verify`, so run it yourself.

For fetch-based checkouts that did not get a remote HEAD from a clone, run
`git remote set-head origin --auto` explicitly when the default-branch cache
is missing or stale. This idempotent command queries the remote and sets
`refs/remotes/origin/HEAD`; ordinary fetches do not maintain that cache, which
the merge guard needs to verify feature branches.

**Second model on a remote lane.** Every remote lane gets a Codex second-model
review on the ChatGPT plan with no human step: ephemeral cloud VMs never hold
Codex credentials, and a persistent environment may hold exactly one Codex login
of its own. On an **ephemeral cloud** the orchestrator runs `task challenge` and
`task review` against the lane's pushed branch from its own local pane, where
Codex is already logged in, and the lane's PR body records that review in its
stage ledger as `reviewed from <host> at <head>` — that orchestrator-side review
is the lane's second model, in the sense § Second-Model Review requires, and
Codex cloud review of the PR covers the integration stage.
A **persistent environment** (the agent devcontainer, Sprites) gets its one
Codex login when the **maintainer** provisions it: the maintainer runs
`codex login` once on that environment, and an agent never does (§ Hard Rules:
a credential write needs the maintainer's explicit request). It then runs Codex
locally; the login stays on that environment and is never copied to another
machine. An ephemeral cloud session does not install the
plugins a repository enables ([docs/guides/claude-code-web.md](docs/guides/claude-code-web.md#account-preferences-account-skills-and-what-does-not-carry-over)),
so the Codex Claude Code plugin runs only where a persistent login exists.
Nothing here sets or asks for an OpenAI API key: the plan, not API credit, pays
for it.

## Second-Model Review (Codex)

A second AI model (the OpenAI Codex CLI) reviews changes on demand — opt-in
for generated repos via the `use_codex_review` answer; this repo dogfoods it.
Local and advisory only: nothing runs in CI, and no `verify`/`ci` step depends
on Codex. Setup and mechanics: `docs/guides/codex-review.md`.

- `task challenge` (→ `challenge:codex`) — adversarial review: challenges the
  architecture and approach; hunts authorization bypasses, data-loss paths,
  unsafe rollback, races, hidden coupling, operational failure modes, and
  needless complexity. Steer it with e.g.
  `task challenge -- --base main focus on the update/migration path`.
- `task review` (→ `review:codex`) — verification checkpoint: double-checks
  the implementation, consistency, and test coverage before the draft PR.
- Both read the repository's **review guidelines** — priorities, the
  severity scale, this repo's invariants — from the one file `.devflow.toml`
  `[review_guidelines]` names ([docs/review-guidelines.md](docs/review-guidelines.md)),
  at the review's *base* revision (merge base; `HEAD` for `--uncommitted`), never
  the working tree, so a change cannot rewrite the instructions that review it.
  `challenge_focus` / `review_focus` there supply a default focus when the
  CLI is given none. See [docs/guides/codex-review.md](docs/guides/codex-review.md)
  "Review guidelines".
- `task codex:gate:enable` / `:disable` / `:status` — the automatic
  Claude Code → Codex stop-gate (the codex plugin's Stop hook reviews each
  editing turn and blocks completion on material findings). Per-repo,
  per-machine state; defaults off. Inside Claude Code the equivalents are
  `/codex:review`, `/codex:adversarial-review`, and `/codex:setup`. The
  toggles are approval-gated (`permissions.ask`), `disable` refuses
  non-interactive shells, and agents must **never disable the gate to get
  past a BLOCK** — adjudicate the finding or escalate to Evan instead.

These tasks slot into the **Dev Loop** above: after `task verify` goes green,
before `task security` and the draft PR — and, where the skill's supported topology holds (`origin`
is the repository the PR will target) and its config-shape section passes the
compatibility check in § "Rigor and Strategy", the procedure for running them to
convergence is the vendored confidence-stage skill (`/review`, or the retired
`/gauntlet` at the current pin), entered by reading its `SKILL.md`; otherwise
this section plus the Dev Loop's invariants are the procedure. What follows here
is the policy that skill
runs under; where the two disagree, this file wins. Codex cloud review is also connected to this repo's PRs —
it posts inline comments only for high-priority findings. During the integration stage,
accept its clean comments, reviews, or reactions only under the current-head
cycle above: stale activity is not evidence for the current commit, and a lone
👀 that disappears or never resolves is an incomplete attempt.

**Both procedures for that cycle live here**, because a repository can answer
`use_codex_review` yes and `use_skills_sync` no. Where the resolved integration
cap is positive, post `@codex review` on entry and after every remediation push
while a cycle remains under the `integration` cap — a remediation push with no
cycle left is the cap-reached escalation, not a trigger — keep the
comment ID returned for that trigger, and give each attempt a full 10–15 minute
window, re-triggering once after an incomplete first attempt.
(Where the resolved integration cap is 0, no cloud review is triggered and that
condition drops out of the handoff check; every other gate still applies.)
If both attempts are incomplete, stop and escalate without reporting green. That
is why [docs/guides/codex-review.md](docs/guides/codex-review.md) delegates them
to this file rather than restating either. **Where the pinned checker is
vendored** — it is, in this repo — never hand-roll the polling:
`.claude/skills/integrate/assets/check-codex-cloud-review.sh` is the required
implementation (`reserve` the cycle against the
captured head *before* posting the trigger, then `attach` with
`--trigger-id <comment id>`, then `check`), and
its `settle` subcommand records the disposition of a badged finding stated
outside an inline thread.
On a head that MOVED, one step comes first — but only where the pinned checker
implements it. `carry` asks whether an existing cycle's verdict already attests
the new head (exit 0: post no trigger, go straight to `check`; exit 17: reserve
the ordinary cycle; exit 14: the PR is merged or closed, so stop). A pin that
predates it has no `carry` subcommand and exits 2 through its usage fallback,
which would BLOCK integration rather than run the ordinary per-head review — so
confirm the capability before relying on it (`check-codex-cloud-review.sh
--help` listing `carry`) and take the ordinary `reserve` flow when it is absent.
`check` runs either way, and on a carrying cycle it runs the same evidence scan
it always runs and re-derives the identity immediately before any verdict it
reaches.
**Where it is not vendored**, the same contract is satisfied by hand: post the
trigger, record its comment ID and request time yourself, and poll all four
surfaces — PR reactions (fetched by that exact comment ID), top-level comments,
reviews, and inline review comments. The top-level comment is the surface
hand-rolled pollers forget, and a clean verdict often lands there rather than
as a review, so missing it reports a finished cycle as incomplete. A non-inline
finding is then answered and its disposition recorded on the PR in the ordinary
way; there is no `settle` call to make and none is owed.

**When each of those triggers is posted is a resolved policy value, not this
prose.** `[stage.integration].review_trigger` in `.devflow.toml` — the policy
reader's `stages.integration.review_trigger`, `after-ci` when the key is
absent — times every review the integration stage requests, each
`[stage.integration].finders` entry alike. `after-ci` waits for CI on the head
to conclude green, then posts; `with-push` posts with the push while CI runs
alongside; `after-ci-first` waits for CI on the PR's first head, then posts
with the push after each remediation push. It decides only **when** a review
is requested: it never suppresses a cycle the resolved rounds policy requires
and never adds a request beyond what that policy requires, so the one
legitimate second review cycle on an unchanged head is the one forensic
rigor's `min_rounds = 2` requires. Under every value:

- the handoff check is unchanged — required checks green on the exact head
  and every required review complete or legitimately carried are still required;
- under `with-push` or `after-ci-first`, a cycle whose head's CI then concludes
  failed spends `integration_exempt`, not `integration`. Evidence decides the
  charge — the CI conclusion on that exact head, read when the cycle is
  classified — and an indeterminate CI result charges `integration` normally.
  Its findings are adjudicated as usual, and the fix push still spends a
  `remediation` round;
- when CI fails while a review requested alongside it is pending, the cycle
  still waits for that review's terminal result, or is reported incomplete;
- carry and the base-merge exemption apply exactly as § "Dev Loop" and
  § "Rigor and Strategy" state, whatever the timing;
- re-running a CI-only infrastructure failure never re-requests a review.

Like carry, the timing takes effect only where the vendored integration stage
implements it; at a pin that does not, every request waits for CI, which is
`after-ci`.

**Codex Automatic reviews must stay disabled.** Codex triggers a cloud review
on three events: opening a PR for review, marking a draft ready, and an
explicit `@codex review`. The first two fire too late to inform a draft
workbench, and the second is actively harmful here — `gh pr ready` would kick
off a fresh asynchronous review *after* the gate that was supposed to complete
the automated work, so promotion would launch work after the handoff check. The
lifecycle therefore uses explicit `@codex review` requests while the PR is
draft, per the current-head cycle above. They are disabled, platform-wide:
personal Auto review is off, and the repository's Auto code review preference
and its review **Trigger** are both on **Follow personal** — confirmed by the
maintainer 2026-08-13 and recorded under docs/CHECKLIST.md's [human-only]
item. Nothing in the lifecycle gates on it. One thing is worth telling the
maintainer: if a Codex cloud review ever fires **unsolicited** — after a push
or a promotion that no `@codex review` comment triggered — say so; that is
the signature of the knobs drifting back on (observed and corrected
2026-08-10). Reporting an anomaly you happened to observe is not a check to
run, and nothing waits on it.

**Treat Codex findings as hypotheses, not authority.** For every finding:

1. Verify it against the actual implementation, surrounding code,
   requirements, and tests.
2. Classify it: confirmed, plausible but unproven, or false positive.
3. Fix only confirmed findings; add or improve regression tests where
   appropriate.
4. Explain why any rejected finding is incorrect or irrelevant.
5. Re-run the round gate (`task verify`, or the lighter gate where the
   spent-budget rule above permits it) and the other relevant gates after fixes.
6. Post the stage ledger for the round (§ "Stage Ledger"), then finish the
   round with an adjudication table — at minimum finding →
   reviewer priority → **adjudicated** priority → classification → evidence →
   action, plus the round-2 provenance column — and record it; the skill
   adds the per-branch adjudication ledger the rows are written to.

**Between rounds, check what the findings are about.** Those six steps are all
*per-finding*, so a reviewer can be right every round while the loop as a whole
diverges: each fix adds surface, the next round attacks that surface, and the
findings stay individually defensible right up to the cap. Before starting a
round's fixes, ask where they *live* — in the change you set out to make, or in
code that exists only because an earlier round asked for it. **A round whose
findings are all about the previous round's fix is the tell**, and it is
visible in round 2 — the first round that can show it. Do not wait for the
pattern to be unmistakable in round 3, by which point only one round is left.

**Round 2 is the checkpoint, not a suggestion.** Under the two-consecutive
exit the cap is no longer the only thing standing between you and a loop that
feeds on itself, so the check has to happen where it first can. At round 2,
for every finding, say on the adjudication table whether its subject exists
only because an **earlier round of this same stage** added it. A finding that
does gets adjudicated with one of four dispositions written out: **delete**
the scaffolding (which moots the finding — see below), **restructure it to
invariants** (deletion by abstraction — see below), **split the mechanism out**
(only when and exactly as harmon-devkit's `specs/dev-flow-v2.md` § "The split
strategy" allows: its eligibility condition, all four parts, and no exception
to the stage's exits or cap), or state that it is in scope and why the change
genuinely needs it. What is not allowed is hardening round-1's scaffolding by
reflex and letting round 3 attack the result.

**Integration owes the same checkpoint from Codex cycle 2 onward.** Before
any remediation push, record for every finding on the adjudication table whether
its subject exists only because an earlier remediation push of this integration
stage added it. For each such finding, write one of the three dispositions:
**delete** the scaffolding, **restructure it to invariants**, or retain it with
an explicit explanation of why it is in scope and the change needs it. This
provenance checkpoint is owed at every cycle from cycle 2, not just once.

A nonempty integration cycle whose findings are **all** about subjects added by
an earlier remediation push is the unmistakable **tell**: the stage is feeding
on its own fixes. Answer it by deleting the added code, restructuring it to an
invariant, or stopping and filing the unresolved P2s together as one follow-up
issue; never make another hardening push. Record the delete / restructure /
stop-and-file disposition on the adjudication table. A keep-with-reason
disposition on an individual finding does not authorize another hardening push
when the whole cycle meets the tell.

The tell forbids another hardening push. A push that deletes or restructures
the self-feeding surface is permitted within the `remediation` cap; otherwise
settle its P2s by filing. Record the remedy on the table.

**Filing settles P2s only.** A tell cycle holding a confirmed P0/P1 is an
escalation that **keeps the PR draft**. Escalation for a self-feeding integration
stage **leads with descoping**: recommend removing the added surface first,
with the findings and provenance as evidence. Filing a confirmed P0/P1 never
authorizes promotion.

**A second finding of the same kind calls for a surface sweep before it is
fixed.** Find every surface that states or feeds the rule — the earlier finding's
fix counts as one already-covered surface — then fix the confirmed cause across
the rest of that set in one remediation round. The sweep never overrides the
checkpoint above: on a cycle that meets the tell it licenses no hardening push.
Two recurring shapes require this check: copies of a rule across root/template twins and documentation, and
an input surface being enumerated one member at a time (for example, local Git
configuration inputs to canonical-diff identity). Fixing only the newly named
copy or input invites the next cycle to rediscover the same defect elsewhere.

**Deleting the added code is a legitimate way to converge.** When a
round's findings are about scaffolding rather than the change, weigh removing
that scaffolding against hardening it once more — a remediation can be correct
in the abstract and wrong for the artifact. A documentation guide that has
grown a hand-rolled process supervisor earns real, defensible P1s about per-run
state, process-group supervision, and PID reuse; every one of them becomes moot
when the recipe is deleted instead of hardened. That is not giving up on the
findings — and it is not a way to re-score the round that raised them. A
confirmed P0/P1 keeps its adjudicated priority for its own round whether the
remedy is a fix or a deletion; the remedy either way is input to the **next**
round, and only that later round's review of the changed tree counts toward
convergence. What deletion buys is that the next round finds nothing left to
re-raise. Name the mooted findings
in the adjudication table *and* in the message of the commit that removes the
code — the table is scrollback, but the commit is why the code is gone, and it
is the record a later round or a different session can still find.

**Restructuring to invariants is the same move where deletion is unavailable**
— deletion by abstraction. When the artifact is a spec or a document whose
accreted procedure-prose *cannot* simply be dropped because earlier rounds
legitimately demanded it, replace the attackable procedure with the
universally-quantified property it was approximating, delegate the mechanism to
the implementation surface that can be tested, and carry the review's attack
scenarios over as required test cases. The next round finds no wording seam to
attack, and the obligation is preserved rather than dropped — which is what
separates this from quietly deleting a requirement. Name it on the table and in
the commit message exactly as a deletion is named.

One endpoint is worth knowing: if the deletion empties the change *entirely*,
there is no round to converge on — `codex-review.sh` refuses an empty scope
non-zero by design, so the stage cannot pass and re-running will not change
that. Treat it as the answer rather than a failure to work around: a change
that has become empty is abandoned, not reviewed clean.

**Severity gating.** Both tasks ask Codex to label every finding on the
P0–P3 scale whose **single normative statement** is
[docs/review-guidelines.md](docs/review-guidelines.md) ("Severity scale") —
not inherited from the Codex CLI's own labels, so the gate keeps its meaning
if Codex changes its output. `scripts/codex-review.sh` sends the same lines
and `task test:codex-review` fails when the two differ; every other site,
this paragraph included, points there rather than restating the levels. A
finding badged off that scale, or not badged at all, is adjudicated as **at
least a P2**. A label
is a hypothesis and the **adjudicated** severity is the verdict — P3 included,
whatever reviewer produced it. The sidecar records what is *deferred*, so an entry is
owed only for a finding left unresolved and carried forward — one fixed in
place, or adjudicated genuinely cosmetic, leaves nothing to defer. What the
badge may never do is skip the adjudication that decides which it is.
**Only P0 and P1 gate the local loops.** Adjudicate P2s too — never suppress
or ignore one — but carry them to the integration stage rather than spending
a local round on them. A P2 you judge worth fixing
immediately may of course be fixed in place; it just does not hold the stage
open.

**Deferring P2s.** The durable record is the **PR description**: list every deferred
P2 under a `## Deferred findings` heading as an unchecked task-list item —
`- [ ] <file:line> — <finding>` — with enough detail to adjudicate it later.
This is not bookkeeping: `task challenge` and `task review` run locally and
their output is ephemeral, and the cloud reviewer reposts only high-priority
findings, so a P2 that is not written into the PR body is simply lost.

Record each one **the moment you defer it**, and never twice. Challenge and
review both run before `gh pr create`, so there is usually no PR body to write
to yet: it goes to the per-branch sidecar in the git directory, and the sweep
for stray notes happens when you open the PR. The path, the reason it is keyed
by branch and lives outside the worktree, and the append-once matching rule
are the confidence-stage skill's (`.claude/skills/gauntlet/SKILL.md` at the
current pin), with the recipe in
[docs/guides/codex-review.md](docs/guides/codex-review.md) — this file states
only the obligation, because terminal scrollback is not a record: a context
reset between `task challenge` and `gh pr create` would take the findings with
it.

The integration stage settles every entry and **edits the PR body to tick it**
(`- [x] … — fixed in <sha>` / `declined: <reason>` / `filed as #<n>`) in the
same round. The checkbox is the resolution state: an entry left unchecked is
open work, so a later round — or a different session — can tell at a glance
what it still owes without re-adjudicating what is done. That obligation is
stated here and in the Dev Loop above, and holds whether or not the optional
integration skill (`/integrate`, or the retired `/shepherd` at an older pin)
is installed to automate it.

**Loop cap and exit:** a stage — challenge and review counted separately —
ends when **two consecutive rounds adjudicate to zero P0 and zero P1
findings**, and never on "findings fixed" alone. Those rounds may be empty,
all-P2 as labeled, or P1-labeled and adjudicated down to P2; what counts is
the **adjudicated** column of the table, not the reviewer's label, and the
second such round is itself the confirmation, so no further run is owed. A
stage whose resolved cap is **0 never opens**: zero rounds run, there is
nothing of its own to adjudicate, and none of the three exits below is what
closed it — it was never open, and every deterministic gate and adjudication
obligation elsewhere is unaffected. For any stage whose cap is 1 or more, two
exits are faster still than the two-consecutive rule. A round with **no
findings at all** ends the stage by itself **once the stage has run at least
`min_rounds` rounds** (`0 <= min_rounds <= cap`, resolved from the review
policy in `.devflow.toml`; the built-in fallback if the file is absent uses
1) — an empty round is exactly the old rule's clean re-run, so neither a
trivial change nor a clean post-fix re-run pays for a confirmation pass, and
a floor above 0 only stops that shortcut being taken before the policy's
minimum work has happened. The other two exits need no separate floor check:
the two-consecutive exit runs two rounds by definition regardless of the
floor, and the capped-clean exit runs exactly the cap, which is always
`>= min_rounds` by construction — so `min_rounds` constrains the empty-round
exit alone. And a **capped final round** — including a cap of exactly 1,
where the single round is both the first and the last — that adjudicates to
zero
P0/P1 also ends the stage by itself: the confirmation it would otherwise owe
is a run the cap forbids, and a rule that strands a stage holding a clean
last round and no valid exit would be wrong — the cap bounds work, it does
not manufacture escalation. What the rule spends is bounded the other way
too: a stage pays at most one round confirming convergence, where the old
practice could spend every remaining round re-proving a change nobody still
disputed. Two things ride along with the exit: every P2
deferred during the stage must already be recorded in the sidecar (an exit
that drops a P2 is not an exit), and round 2 owes the scaffolding checkpoint
above. Each stage's cap is the one resolved from `.devflow.toml` per § "Rigor
and Strategy" (challenge → fix →
re-challenge, and likewise for review), counted separately per stage; if
P0/P1 disagreement persists at the cap, stop and surface it to Evan instead
of iterating further — escalation at the cap is for P0/P1 that **persist**,
nothing else. Evan may always ask for more rounds — convergence is a
floor on when you may stop, not a ceiling on what he can order.

**Integration convergence:** a Codex cycle is **clean** when it adjudicates to
zero P0/P1; P2-only counts as clean. One terminal clean current-head cycle with
every finding settled ends the stage; a P2-only cycle 1 whose findings are
all declined or filed needs no second cycle on that unchanged head.

Enforcement in the exit engine and integrate skill is
[evanharmon1/harmon-devkit#1272](https://github.com/evanharmon1/harmon-devkit/issues/1272).

**Integration fixing ceiling: two consecutive clean Codex cycles.** Once two
consecutive cycles adjudicate clean, no further remediation push is made for
P2 findings; settle them without a push, declined with evidence or filed
together as one follow-up issue. A confirmed P0/P1 from any reviewer, including
a late human review, breaks the clean streak and is fixed within the remaining
`remediation` cap as before. Record each disposition, reply in affected threads,
record non-inline dispositions with `settle` (or the recorded-comment equivalent
where the checker is absent), and tick deferred PR-body entries. The handoff check
accepts that settlement; every other handoff-check condition still applies.

Count completed Codex cycles, including exempt cycles, separately from remediation
pushes; a carry adds no cycle, and an incomplete attempt or retry is not another
completed cycle. Independent `integration`, `integration_exempt`, and
`remediation` caps still apply. At a cap, persistent P0/P1 or an unreviewed head
is an escalation and the PR stays draft; no cap waives a verdict. This policy
adds no `.devflow.toml` key and never bypasses a failed or indeterminate gate.

One caveat on the automatic stop-gate: the codex plugin's Stop hook applies
its **own** notion of a material finding and may BLOCK on something you have
classified P2. Adjudicate it (fix it, or state the reasoning) — **never**
disable the gate to get past a BLOCK. A BLOCK is settled on its own terms and
against the hook, not against this rule: it neither reopens a stage that has
already converged nor counts as one of that stage's rounds.

## Advisory Review (Greptile)

**Greptile is advisory and orchestrator-triggered.** This is the default;
repository and per-PR reviewer overrides govern its gating status. Automatic reviews are off
via `.greptile/config.json`. The integration stage posts the Greptile trigger
comment, `gh pr comment <n> --repo <owner/repo> --body '@greptileai'`,
once per head it reviews, while the PR is a draft and after CI is green,
then waits a bounded 10–15-minute window (the window this file gives a Codex
attempt). Adjudicate what lands like any reviewer:
findings are hypotheses, inline comments receive per-thread replies, and deferred
findings are recorded and settled. Greptile is
by default not a handoff-check condition: silence or a findings-free trial-ended or credit
notice is neither a blocker nor a finding. Report an unsolicited Greptile review
with no trigger comment: it means the config or dashboard has drifted back on.

## Conventions

Full reference: [docs/conventions.md](docs/conventions.md). Highlights beyond
the workflow rules above:

- `group:action` Taskfile naming (e.g. `lint:shell`, not `shell:lint`); pin
  actions by SHA + `# vX.Y.Z`.
- Work on a feature branch off `main`; never commit directly to `main`. For
  parallel or isolated work take the branch in its own worktree via
  **`task worktree:new -- <name>`** (and `task worktree:rm -- <name>` when
  done) rather than a hand-rolled `git worktree add` — it installs that tree's
  dependencies and proves the hooks fire in it. See
  [docs/conventions.md](docs/conventions.md) § Worktrees, including why
  `-c core.hooksPath=.git/hooks` must never be passed inside one.
- **Git transport** — pushes authenticate over HTTPS via `gh`. Provisioned
  hosts and the devcontainers rewrite GitHub SSH URLs to HTTPS via
  `url.insteadOf` so that git never needs an SSH agent: a headless container
  has none, forwarding one into an interactive container is lockout-prone, and
  `gh` already holds an HTTPS credential that works for both. Never work around
  an SSH failure by pushing to a raw `https://…` URL — a URL push bypasses the
  named remote and leaves stale tracking refs. On an unprovisioned host, force
  the helper and the rewrite against the *named* remote:
  `git -c credential.helper= -c credential.helper='!gh auth git-credential' -c url."https://github.com/".insteadOf="git@github.com:" -c url."https://github.com/".insteadOf="ssh://git@github.com/" -c url."https://github.com/".insteadOf="ssh://git@ssh.github.com:443/" -c url."https://github.com/".insteadOf="ssh://git@ssh.github.com/" push`
  (a credential helper only applies to HTTPS, and `insteadOf` is prefix
  matching — every SSH form needs its own mapping, hence all four).
- **Never gate a template file on `skill_categories`** — filename, `[% if %]`,
  or a computed answer alike. The answer is recorded at scaffold time while
  consumers are told to change categories in `.skills-sync.yaml`, so a gate on
  it is permanently wrong for the repos it was meant to serve. Gate on
  `use_skills_sync` and check for the asset at runtime, the way
  `claim-release.yml` does. `task test:category-gates` enforces it; the
  reasoning is in [docs/conventions.md](docs/conventions.md) under "Template
  authoring".
- Git hooks are managed by lefthook (`lefthook.yml`) and delegate to Taskfile
  targets — don't duplicate logic in hooks or workflows.
- Secrets never go in git; local env via 1Password (`op run` / `op inject`).
- When generating or rotating secrets, keep secret values on stdin and use the
  destination-only helpers:
  `task secret:set:1p VAULT=... ITEM=... FIELD=... [SECTION=...]` for existing
  1Password fields and `task secret:set:gh NAME=... REPO=owner/repo` for GitHub
  repo secrets. Never pass secret values as command arguments, `--body` values,
  exported env vars, or Taskfile vars. The hard rule above still applies:
  agents must not run `secret:set:1p` or otherwise write to a password manager
  without explicit user confirmation for that exact write.
- The skills sync manages ONLY the directories listed on the `# managed:` line
  of `.claude/skills/.SKILLS_PROVENANCE`. Anything else under `.claude/skills/`
  is a local skill this repo owns; never hand-edit a vendored one — change it in
  harmon-devkit and bump the pin.

## Code Style

- Indentation: 2 spaces default; 4 spaces for Python/Terraform/Shell
  (see `.editorconfig`).
- Shell scripts must pass `shellcheck --severity=error` and `shfmt -d`, and stay
  portable across macOS bash 3.2 (no `mapfile`, no `grep -P`) and Linux.
- Keep Taskfile `cmds:` trivial. Inline command strings are **not** seen by
  `shellcheck`/`shfmt` (`lint:shell` only covers `scripts/*.sh`), so non-trivial
  logic — pipelines, conditionals, loops, `curl | bash`, anything with `&&`/`||`
  — belongs in a `scripts/*.sh` file that the task calls. `task test:tasks` guards
  the floor (the Taskfile compiles; setup tasks are safe no-ops), but extracting
  the shell is what actually gets it linted.
- YAML linted with yamllint; workflows with actionlint; markdown with
  markdownlint-cli2.
- Pin third-party GitHub Actions by commit SHA with a trailing version comment and
  manage tool versions with `# renovate:` datasource annotations.

## CI/CD

- `.github/workflows/build.yml` — jobs `changes`, `check`, `repo-guards`, `devcontainer-permissions`, `security`, `template-test` (matrix
  of copier answer profiles), and the aggregate `verify` gate. Gate jobs delegate to
  Taskfile targets; change-detection and aggregate plumbing (`changes` and `verify`)
  call scripts directly, passing event SHAs where applicable. The separate
  `devcontainer-build.yml` uses `devcontainer-changes` for change detection.
  Its `pull_request` trigger carries **no `edited`**: the
  handoff check requires PR-body edits, so a title/body edit must not restart
  the matrix (#1328). Guards that genuinely read the title or body keep
  `edited` in their own workflows.
- `.github/workflows/closing-keywords.yml` — the metadata-only `closing-keywords`
  gate, split out of `build.yml` for exactly that reason. It is a required
  status check keyed by its job id; `task guard:closing-keywords`
  (`scripts/guard-closing-keywords.sh`) is the local pre-flight.
- `.github/workflows/devcontainer-build.yml` — builds the dual-profile
  devcontainer images (bot + dev) and pushes them to GHCR as build caches. The
  root repo dogfoods the same `.devcontainer/` the template generates
  (`task test:devcontainer:root` / `test:devcontainer:dev` smoke-test them).
  Rendered template devcontainers are config-validated (`read-configuration` in
  `template-test`), **not** built per profile — the dogfood build covers every
  profile only because the template `Dockerfile` is kept free of copier
  conditionals (profile-invariant). See `docs/architecture/ci-cd.md`.
- `.github/workflows/publish-harmon-devcontainer.yml` — root-only producer for
  the public shared amd64/arm64 toolchain image. Candidate PRs build without
  registry credentials; trusted `main` publishes immutable source tags and the
  tested helper maintains one reviewed consumer-pin PR. See
  `docs/architecture/devcontainer-image.md`.
- `.github/workflows/claude-{plan,implement,review}.yml` — Claude Code GitHub
  Actions. They (and `release.yml`) authenticate as the CI **GitHub App**
  (`CI_APP_CLIENT_ID` variable + `CI_APP_PRIVATE_KEY` secret) and need the
  `CLAUDE_CODE_OAUTH_TOKEN` secret. See `docs/architecture/security.md`.
  The optional `CLAUDE_CODE_OAUTH_TOKEN_2` enables one zero-usage failure
  fallback and is skipped when absent.
- Dependency updates via Renovate (`renovate.json`); second-model reviews use
  Codex.
- `release.yml` runs release-please: releases stay intentional (merge the rolling
  release PR to cut a tag); `task release:*` remains a manual override.
- `release-content-guard.yml` fails a PR that changes a release-worthy path
  under a non-releasing title (see Development Workflow) — the guard logic is
  `scripts/require-release-title.sh` (unit-tested by `task test:release-title`),
  driven by the `RELEASE_CONTENT_PATHS` var on the `guard:release-title` task.
  Generated repos render the same guard from the `release_content_paths` copier
  answer (empty = no guard).
