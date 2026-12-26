# Decisions (ADRs)

Append-only records of why each choice was made — they stop an agent from
"helpfully" undoing a deliberate choice, and justify **deviations from best
practice**.

Each record captures one choice: its context, the decision, and the **explicit
"not" reasoning** (what was rejected and why). **Supersede, don't edit:** to
change an accepted decision, add a new ADR that supersedes or amends it and mark
the old one's status. Immutability applies once a record is accepted, as the
[meta-ADR](2026-06-19-record-architecture-decisions.md) says; a `Proposed`
record is still open to edits.

- One ADR per file, named `YYYY-MM-DD-<kebab-title>.md` — the date the
  record was filed, fixed at creation and never changed by a later status
  change (a `Proposed` record keeps its filing date when accepted; the
  `Status` line carries the outcome). Records filed under the older numbered
  `NNNN-` convention are renamed to the date form
  ([2026-09-30-rename-numbered-decision-records-by-date.md](2026-09-30-rename-numbered-decision-records-by-date.md)).
  The seed record below follows the same rule through its own mechanism:
  the project template maintains it, so a template update re-titles a
  numbered seed to the date form.
- Start with
  [2026-06-19-record-architecture-decisions.md](2026-06-19-record-architecture-decisions.md)
  — the meta-ADR for the process (Accepted). The project template maintains
  it: its
  name and `Date:` come from the `decisions_seed_date` answer recorded when
  the repository was scaffolded (or when an update first introduced the
  date form), so updates keep improving its content without renaming it.
  Copy it as the starting point for new ADRs — the copy is an ordinary
  record and nothing in its body is seed-specific.
- [2026-07-12-foreman-deterministic-supervisor.md](2026-07-12-foreman-deterministic-supervisor.md)
  — Foreman: a deterministic supervisor for agent-driven delivery
  (Accepted; distribution superseded; arming amended by 2026-08-07).
- [2026-07-14-release-gated-deploys-for-static-sites.md](2026-07-14-release-gated-deploys-for-static-sites.md)
  — release-gated production deploys for static sites (Accepted).
- [2026-08-03-operator-gh-login-in-the-dev-devcontainer.md](2026-08-03-operator-gh-login-in-the-dev-devcontainer.md)
  — the dev devcontainer authenticates as the operator, not the bot (Accepted).
- [2026-08-07-unified-agent-vocabulary.md](2026-08-07-unified-agent-vocabulary.md)
  — use one model-centric agent vocabulary and registry (Accepted; amends 2026-07-12 arming;
  partly superseded by 2026-09-30 (issue classification); D3 amended by 2026-12-26).
- [2026-08-16-method-and-tier-axes.md](2026-08-16-method-and-tier-axes.md)
  — method and tier strategy axes (Accepted; D4 superseded by 2026-08-24; amended and partly
  superseded by 2026-09-30 (issue classification)).
- [2026-08-24-rigor-and-strategy-axes.md](2026-08-24-rigor-and-strategy-axes.md)
  — rigor and strategy execution-policy axes (Accepted; amended by 2026-08-29 (Dev flow v2) and
  2026-09-30 (issue classification)).
- [2026-08-25-versioned-devflow-compatibility-contract.md](2026-08-25-versioned-devflow-compatibility-contract.md)
  — version the devflow compatibility contract (Accepted).
- [2026-08-29-dev-flow-v2-orchestrator-and-results.md](2026-08-29-dev-flow-v2-orchestrator-and-results.md)
  — Dev flow v2: the session orchestrates; results are schema-bound
  (Accepted; D2 amended by 2026-09-13).
- [2026-08-29-name-decision-records-by-date.md](2026-08-29-name-decision-records-by-date.md)
  — name decision records by date instead of sequence number
  (Accepted; amended by 2026-09-30).
- [2026-09-01-adopt-openspec.md](2026-09-01-adopt-openspec.md)
  — adopt OpenSpec for spec-driven changes at the repo root (Superseded by 2026-09-23).
- [2026-09-02-remove-guard-process-kill-hook.md](2026-09-02-remove-guard-process-kill-hook.md)
  — the process-kill guard hook is removed (Accepted; the remaining prose rule was
  later removed by [2026-10-28](2026-10-28-remove-process-termination-hard-rule.md)).
- [2026-09-13-brief-envelope-schema-bound-free-form-body.md](2026-09-13-brief-envelope-schema-bound-free-form-body.md)
  — briefs get a schema-bound envelope around a free-form body
  (Accepted; amends 2026-08-29 (Dev flow v2) D2).
- [2026-09-23-retire-openspec-workflow.md](2026-09-23-retire-openspec-workflow.md)
  — OpenSpec is retired in favor of the existing issue, ADR, and plain-spec workflow (Accepted).
- [2026-09-29-agent-posture-three-posture-model.md](2026-09-29-agent-posture-three-posture-model.md)
  — three postures: dev, bot, and agent (Proposed; agent merge deny superseded by 2026-10-07;
  amended by 2026-10-10 (force pushes outside the default branch) and 2026-10-10
  (GET-only API reads)).
- [2026-09-30-classify-issues-by-impact-risk-complexity-and-derive-the-tier.md](2026-09-30-classify-issues-by-impact-risk-complexity-and-derive-the-tier.md)
  — classify issues by impact, risk, and complexity, and derive the tier
  (Accepted; amended by 2026-10-01 (Tier as a label), 2026-10-01 (Priority AI axis),
  2026-10-05 (filing rule and organization walk) and 2026-12-26 (implementer tier)).
- [2026-09-30-rename-numbered-decision-records-by-date.md](2026-09-30-rename-numbered-decision-records-by-date.md)
  — rename numbered decision records by date (Accepted).
- [2026-10-01-store-the-tier-as-a-label-on-every-owner-type.md](2026-10-01-store-the-tier-as-a-label-on-every-owner-type.md)
  — store the Tier as a label on every owner type (Accepted; amends 2026-09-30 (issue classification) D2).
- [2026-10-01-add-a-priority-ai-axis-suggested-by-agents.md](2026-10-01-add-a-priority-ai-axis-suggested-by-agents.md)
  — add a Priority (AI) axis, p0–p4, suggested by agents (Accepted; amends 2026-09-30 (issue classification) D2 and D3).
- [2026-10-05-file-unclassified-issues-with-needs-triage-and-walk-organizations-standalone.md](2026-10-05-file-unclassified-issues-with-needs-triage-and-walk-organizations-standalone.md)
  — file unclassified issues with needs-triage and walk organizations standalone
  (Accepted; amends 2026-09-30 (issue classification) D4 and D6).
- [2026-10-07-bot-and-agent-postures-carry-no-merge-guards.md](2026-10-07-bot-and-agent-postures-carry-no-merge-guards.md)
  — bot and agent postures carry no merge guards; the ruleset is the boundary
  (Accepted; supersedes in part 2026-09-29 (three postures)).
- [2026-10-10-accept-force-pushes-outside-the-default-branch-in-the-agent-posture.md](2026-10-10-accept-force-pushes-outside-the-default-branch-in-the-agent-posture.md)
  — accept and document that the agent posture's force-push denies do not stop force pushes
  outside the default branch (Accepted; amends 2026-09-29 (three postures)).
- [2026-10-10-route-agent-posture-api-reads-through-a-get-only-wrapper.md](2026-10-10-route-agent-posture-api-reads-through-a-get-only-wrapper.md)
  — route the agent posture's API reads through a GET-only wrapper and deny raw `gh api`
  (Accepted; amends 2026-09-29 (three postures)).
- [2026-10-11-server-side-base-catch-up.md](2026-10-11-server-side-base-catch-up.md)
  — catch a PR up to its base with GitHub update-branch; a local merge is the fallback,
  and a server-side catch-up spends no remediation round (Accepted).
- [2026-10-13-branch-aware-git-merge-guard-hook.md](2026-10-13-branch-aware-git-merge-guard-hook.md)
  — replace the `git merge` ask rules with an allowlist-shaped, branch-aware merge guard
  hook (Accepted).
- [2026-10-18-route-ci-jobs-by-class.md](2026-10-18-route-ci-jobs-by-class.md)
  — route jobs by execution requirement with four runner variables and an
  independent disposable-host fallback for isolated work (Accepted).
- [2026-10-23-route-core-scaling-jobs-to-a-multicore-class.md](2026-10-23-route-core-scaling-jobs-to-a-multicore-class.md)
  — add measured core-scaling placement as the fifth routing class (Accepted; amends 2026-10-18).
- [2026-10-28-remove-process-termination-hard-rule.md](2026-10-28-remove-process-termination-hard-rule.md)
  — remove the general process-termination approval rule at the maintainer's request
  (Accepted; amends 2026-09-02).
- [2026-12-20-rename-the-bottom-model-tier-to-micro.md](2026-12-20-rename-the-bottom-model-tier-to-micro.md)
  — rename the bottom model tier from `local` to `micro`, keeping `local` as a deprecated
  alias until #2299 (Accepted; amends 2026-08-16 and 2026-09-30).
- [2026-12-26-keep-the-implementer-tier-independent-of-the-rigor.md](2026-12-26-keep-the-implementer-tier-independent-of-the-rigor.md)
  — keep the implementer tier independent of the rigor (Accepted; amends 2026-09-30 (issue classification) D5; exception to 2026-08-25).
- [2026-12-26-let-claude-review-a-claimed-target.md](2026-12-26-let-claude-review-a-claimed-target.md)
  — let a Claude review run on a target that already carries a claim label
  (Accepted; amends 2026-08-07 D3).
