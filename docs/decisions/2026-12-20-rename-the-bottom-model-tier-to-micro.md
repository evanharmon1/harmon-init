# Rename the bottom model tier from `local` to `micro`

Date: 2026-12-20
Status: accepted

Amends [2026-08-16-method-and-tier-axes.md](2026-08-16-method-and-tier-axes.md)
and [2026-09-30-classify-issues-by-impact-risk-complexity-and-derive-the-tier.md](2026-09-30-classify-issues-by-impact-risk-complexity-and-derive-the-tier.md)
for the name of the bottom rung only. Neither record is edited.

## Context

The tier ladder is `local → economy → standard → frontier → apex`. Every rung
above the bottom names a capability. The bottom rung names a place, `local`,
which says where a model runs rather than what it can do. Schema version 2
already dropped the v1 `endpoint = "local"` binding (#1047): where a model runs
is a harness fact, recorded by the registry's `-local` harness variants, and a
bottom-rung model can be hosted. `coder-30b` and `muse-glimmer` sit on that rung
today, and the name leads readers to assume a self-hosted endpoint the
resolver never requires.

The vendored reference reader in harmon-devkit (v0.83.0) already accepts the
new name with an alias window, so the root reader, the registry, the label
vocabulary and the documentation lag behind it.

## Decision

1. **The bottom rung is `micro`.** The ladder is
   `micro → economy → standard → frontier → apex`. `micro` names a capability,
   the smallest qualified model, independent of where it runs. No cell of
   `[tier.matrix]` moves rung, and no model changes rung.
2. **`local` is a deprecated alias for a transition window.** The `tier_order`
   a policy declares names the bottom rung. The canonical ladder and the
   previous ladder, with `local` at the bottom, are both accepted, and a policy
   that still declares `local` resolves exactly as it did before. The other
   spelling, wherever it appears (a role or rigor-profile tier, a matrix cell,
   a registry model tier, a stored `tier:local` label, a `tier:<role>:local`
   label, a pin, an operator instruction), resolves as the declared rung with a
   `tier-alias` warning. It is never treated as unknown.
3. **A mixed ladder is refused.** A `tier_order` naming both spellings, or
   either spelling anywhere but the bottom, is a policy error whose message
   names the canonical ladder.
4. **Labels are renamed, not re-derived.** `tier:micro` and the five
   `tier:<role>:micro` labels are provisioned. `tier:local` and the five
   `tier:<role>:local` labels are retired, renamed to their `micro` twins:
   rename each in place before the first provisioning run at the release that
   ships `micro`, or, where both already exist, migrate with guarded
   `--prune --migrate <old>=<micro twin>`, which accepts no other destination.
   The reconciler writes the bottom rung in the spelling the repository's policy
   declares, collapses an unpinned issue carrying both spellings to that
   spelling, and never removes a Tier label before writing its replacement.
5. **One ladder definition.** `scripts/lib/tier-ladder.mjs` is the single
   definition the reconciler, `registry-roles.mjs` and the registry validator
   import, and a test fails when it disagrees with the policy reader.
6. **`scripts/devflow-resolve.py` stays on the schema-version-1 vocabulary.**
   It resolves only v1 policies, whose ladder and `endpoint = "local"` binding
   were `local`-specific, so it keeps `local` unchanged and says so beside its
   `LADDER`. It is not taught the alias.

## Alias window

The alias, and every place that accepts `local`, is removed by
[#2299](https://github.com/evanharmon1/harmon-init/issues/2299). The removal
condition is that the harmon-devkit reference reader drops the alias and every
consumer repository has adopted a harmon-init release that declares `micro`, so
no live `tier_order`, registry, or label still spells the bottom rung `local`.

## Not chosen

- **Renaming without an alias.** Every consumer's `.devflow.toml`, registry and
  live labels would stop resolving at the release that ships the rename, before
  a standardization pass could update them.
- **Keeping `local` and documenting it as a capability.** The word keeps
  reading as a deployment location, which is the confusion this record exists
  to remove.
- **Accepting both spellings in one ladder.** Two names for one rung in the
  ordered list make the rank of every other rung ambiguous; refusing it keeps
  the ladder a total order with one name per rung.
