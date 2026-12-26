# Let Claude review a claimed target

Date: 2026-12-26

## Status

Accepted. The maintainer decided this by accepting
[#2324](https://github.com/evanharmon1/harmon-init/issues/2324).
Amends D3 of [ADR 2026-08-07 (agent vocabulary)](2026-08-07-unified-agent-vocabulary.md)
for reviews of a claimed target only.

## Context

D3 says that every Claude Actions run (`plan`, `implement` or `review`) acquires
a claim and always releases it. The review workflow therefore refused to start
on a target that already carried a `claim:*` or `agent:*` label, as the plan and
implement workflows do.

That blocked reviews where they are needed. In an orchestrated lane, the dev
loop mirrors the issue's claim onto the lane's draft pull request and keeps it
there until handoff. The lane asks for its cloud reviews in that same period, so
its request for a Claude review always failed. The only way forward was to
remove the claim label, although the claim was still active.

## Decision

1. A review run on a target that already carries a `claim:*` or `agent:*` label
   goes ahead. It neither adds nor removes a claim label.
2. On an unclaimed target, a review run still acquires `claim:claude` and
   releases it when the run ends, also after a failure, a step timeout or a
   cancellation.
3. A review run still refuses to start when it cannot read the target's labels,
   or when its own label will not apply.
4. The plan and implement workflows do not change. They refuse a claimed target.

The claim exists to stop a second worker on the same target. A review is not a
second worker: it has read-only access to the repository contents, it cannot use
the Edit, Write and Bash tools, and it only comments.

## Not

- **Remove the claim from the pull request before each review request, and put
  it back afterwards.** This was the workaround. It breaks the rule that the
  draft pull request mirrors the issue's claim, and the pull request looks free
  to another worker while the label is off.
- **No claim handling in the review workflow at all.** A review of an unclaimed
  pull request would then run with no label that says Claude is busy there.

## Consequences

- A lane can request a Claude review while its claim stays on the draft pull
  request.
- On a claimed target, no label shows that a review is running. The claim label
  belongs to whoever set it, and the review leaves it in place.
- A stale claim label blocks `plan` and `implement` mentions, but not reviews.
- Generated repositories that turn on `use_claude_review` get the new behaviour
  with their next `copier update`.
