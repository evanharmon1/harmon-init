# Keep the implementer tier independent of the rigor

Date: 2026-12-26
Status: accepted

Amends [2026-09-30-classify-issues-by-impact-risk-complexity-and-derive-the-tier.md](2026-09-30-classify-issues-by-impact-risk-complexity-and-derive-the-tier.md)
D5, the resolution order, for the implementer tier only.

## Context

The rigor sets how much review and budget a run gets. The issue's Tier, derived
from Risk × Complexity, sets the implementer's model tier. D5 ranked `rigor:*`
above the derived Tier, so choosing any rigor turned it off. On a critical-risk
`xl` issue (Tier `apex`), naming the default rigor or using a `[run.*]` profile
gave a `standard` implementer and `rigor:cursory` an `economy` one, undisclosed
([#2100](https://github.com/evanharmon1/harmon-init/issues/2100)).

## Decision

1. **The implementer tier** resolves from the first of these that applies:
   an operator tier instruction, a pinned Tier, a `tier:implementer:*` label,
   the derived Tier, the resolved rigor profile's `implementer_tier`.
2. **A rigor choice is not on that list**, whether it comes from the operator, a
   `rigor:*` label or a run profile. It selects rounds, breadth and the other
   roles' tiers. A derived Tier that differs from the profile is disclosed as
   off-profile, as before.
3. **A Tier that cannot be computed** (a partial or conflicting classification,
   or a policy without `[tier.matrix]`) keeps its result. With a chosen rigor
   the profile decides and resolution succeeds; without one it is indeterminate.
   Stopping in both cases would stop every classified issue in a repository
   without a matrix. The cost: two conflicting Risk labels plus `rigor:cursory`
   still give an `economy` implementer.

## A reviewer below the implementer is disclosed, not raised

Maintainer's ruling, 2026-12-26: a reviewer that resolves below the implementer is
disclosed (`role-tier-floor`), as D5 has it, and never raised. Schema version 3 is
to tie the reviewer to the implementer ([harmon-devkit#2263](https://github.com/evanharmon1/harmon-devkit/issues/2263)),
so a second mechanism in version 2 would be short-lived. The cost: in 9 of the 24
combinations of six rigors and the derived Tiers `economy` to `apex`, the
reviewer ranks below the implementer; for `apex`, at every rigor but forensic.

## Consequences

- **The tier can also go down.** Forensic rigor on an `xs`, low-risk issue used to
  give a `frontier` implementer. It now gives `micro`, the issue's derived Tier,
  which no configured family can run in this repository today: the reader warns
  `tier-unachievable`. High rigor buys more review, not a stronger implementer.
  To get one, give an operator tier instruction or pin the Tier.
- Runs under a `[run.*]` profile use each issue's Tier, and cost accordingly.
- harmon-devkit's vendored reader follows this order from the release that
  carries [harmon-devkit#2054](https://github.com/evanharmon1/harmon-devkit/issues/2054).
  An older skills pin still lets a chosen rigor decide.
