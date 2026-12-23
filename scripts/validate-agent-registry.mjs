#!/usr/bin/env node

import fs from 'node:fs'
import path from 'node:path'
import process from 'node:process'
import { fileURLToPath } from 'node:url'
import { createSchemaValidator } from './lib/json-schema-subset.mjs'
import { canonicalTier } from './lib/tier-ladder.mjs'

// REPO_ROOT — resolved from this script's own location, not the caller's cwd,
// so a role/finder's repo-relative result_schema path (e.g.
// "ai/schemas/result.challenger.schema.json") checks against the real schema
// tree even when the registry document under validation lives in a tmpdir
// copy (scripts/test-agent-registry.sh's mutation tests) or an unrelated cwd.
const REPO_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')

const registryPath = path.resolve(process.argv[2] ?? 'agent-registry.json')
const schemaPath = path.resolve(
  process.argv[3] ?? path.join(path.dirname(registryPath), 'agent-registry.schema.json')
)

function loadJson(file) {
  try {
    return JSON.parse(fs.readFileSync(file, 'utf8'))
  } catch (error) {
    console.error(`agent registry: cannot read valid JSON from ${file}: ${error.message}`)
    process.exit(1)
  }
}

const registry = loadJson(registryPath)
const schema = loadJson(schemaPath)
const errors = []
const engine = createSchemaValidator(schema)

try {
  engine.assertSupportedSchema(schema)
} catch (error) {
  console.error(`agent registry: invalid or unsupported schema: ${error.message}`)
  process.exit(1)
}

function duplicateSlugs(rows) {
  const seen = new Set()
  return rows.map((row) => row.slug).filter((slug) => seen.has(slug) || !seen.add(slug))
}

function semanticError(message) {
  errors.push(`registry: ${message}`)
}

errors.push(...engine.validate(registry, schema, '$registry'))

// A caller can supply a legacy schema that does not require kind. Check it
// before selecting the fields below, even when that schema accepts the row.
const REQUIRED_FINDER_FIELDS = {
  agent: ['harness', 'family', 'prompt_file', 'role'],
  cli: ['normalizer', 'invocation', 'raw_shape', 'severity_map', 'role'],
  pr: ['collection', 'trusted_actor_id', 'trusted_actor_login', 'raw_shape', 'severity_map']
}
if (Array.isArray(registry?.finders)) {
  for (const finder of registry.finders) {
    if (typeof finder?.kind !== 'string' || !Object.hasOwn(REQUIRED_FINDER_FIELDS, finder.kind)) {
      semanticError(
        `finder ${finder?.slug}: set kind to cli for local-cli, pr for pr-cloud, or agent for a role agent`
      )
    }
  }
}

// Cross-record constraints cannot be expressed by the structural schema alone.
if (errors.length === 0) {
  const familySlugs = new Set(registry.families.map((family) => family.slug))
  const harnessesBySlug = new Map(registry.harnesses.map((harness) => [harness.slug, harness]))

  for (const slug of duplicateSlugs(registry.families))
    semanticError(`duplicate family slug: ${slug}`)
  for (const slug of duplicateSlugs(registry.harnesses))
    semanticError(`duplicate harness slug: ${slug}`)
  const legacyClaimOwners = new Map()
  for (const family of registry.families) {
    for (const label of family.legacy_claim_labels ?? []) {
      const owner = legacyClaimOwners.get(label)
      if (owner) {
        semanticError(
          `legacy claim label ${label} is shared by families ${owner} and ${family.slug}`
        )
      } else {
        legacyClaimOwners.set(label, family.slug)
      }
    }
  }
  for (const slug of duplicateSlugs(registry.foreman_adapters)) {
    semanticError(`duplicate Foreman adapter slug: ${slug}`)
  }

  // The one check of a row that names a harness: the harness is registered,
  // accepts the family and, when the row names a role, supports that role.
  function checkHarness(label, harnessSlug, familySlug, role = null) {
    const harness = harnessesBySlug.get(harnessSlug)
    if (!familySlugs.has(familySlug)) {
      semanticError(`${label} references unknown family ${familySlug}`)
    }
    if (!harness) {
      semanticError(`${label} references unknown harness ${harnessSlug}`)
      return
    }
    if (
      harness.family_constraint.kind === 'fixed' &&
      harness.family_constraint.family !== familySlug
    ) {
      semanticError(
        `${label} references harness ${harnessSlug}, which is fixed to family ${harness.family_constraint.family}`
      )
    }
    if (role !== null && !harness.roles.includes(role)) {
      semanticError(
        `${label} references harness ${harnessSlug}, which does not support role ${role} (roles: ${harness.roles.join(', ')})`
      )
    }
  }

  // Broker harnesses look up identifiers across every value of cli_ids.
  const cliIdOwners = new Map()
  for (const family of registry.families) {
    // A family with no model line has nothing to claim, dispatch, or record:
    // the implementer-record labels and org fields (#1517) would provision a
    // family whose `model:*` / `model-version:*` values never exist.
    if (family.models.length === 0) {
      semanticError(`family ${family.slug} has no model lines — models[] needs at least one`)
    }
    for (const slug of duplicateSlugs(family.models)) {
      semanticError(`family ${family.slug} has duplicate model slug: ${slug}`)
    }
    for (const model of family.models) {
      for (const [harnessSlug, cliId] of Object.entries(model.cli_ids ?? {})) {
        checkHarness(`family ${family.slug} model ${model.slug} cli_ids`, harnessSlug, family.slug)
        if (typeof cliId !== 'string' || cliId.trim().length === 0 || cliId !== cliId.trim()) {
          semanticError(
            `family ${family.slug} model ${model.slug} cli_ids.${harnessSlug} must be a non-empty string without surrounding whitespace`
          )
          continue
        }
        const owner = cliIdOwners.get(cliId)
        const line = `${family.slug}/${model.slug}`
        if (owner && owner !== line) {
          semanticError(`CLI id ${cliId} is shared by ${owner} and ${line}`)
        } else {
          cliIdOwners.set(cliId, line)
        }
      }
    }
    if (harnessesBySlug.has(family.slug)) {
      semanticError(`slug ${family.slug} is both a model family and a harness`)
    }
  }

  for (const [name, namespace] of Object.entries(registry.labels)) {
    if (namespace.prefix !== name) semanticError(`${name} label prefix must be ${name}`)
    if (namespace.axis !== 'model') semanticError(`${name} labels must use the model axis`)
    if (!namespace.scopes.includes('family') || !namespace.scopes.includes('model')) {
      semanticError(`${name} labels must support family-level and optional model-level forms`)
    }
    if (namespace.arming !== false) semanticError(`${name} labels must never arm dispatch`)
  }

  for (const harness of registry.harnesses) {
    const constraint = harness.family_constraint
    if (constraint.kind === 'fixed') {
      if (!constraint.family) {
        semanticError(`harness ${harness.slug} has a fixed family constraint without a family`)
      } else if (!familySlugs.has(constraint.family)) {
        semanticError(`harness ${harness.slug} references unknown family ${constraint.family}`)
      }
      if (Object.hasOwn(constraint, 'default_family')) {
        semanticError(
          `harness ${harness.slug} has a default_family on a fixed constraint — fixed constraints use family, not default_family`
        )
      }
    } else if (constraint.kind === 'broker') {
      if (Object.hasOwn(constraint, 'family')) {
        semanticError(
          `harness ${harness.slug} has family ${constraint.family} on a broker constraint — did you mean default_family?`
        )
      }
      if (
        Object.hasOwn(constraint, 'default_family') &&
        !familySlugs.has(constraint.default_family)
      ) {
        semanticError(
          `harness ${harness.slug} broker default_family references unknown family ${constraint.default_family}`
        )
      }
    }

    // Provider-rewired harnesses are named claude-code-<fixed-family>, optionally
    // with a -local suffix for a local-endpoint variant of the same family (ADR
    // 2026-08-07 D9 amendment) — claude-code-qwen-local stays fixed to family "qwen",
    // not a separate "qwen-local" family.
    if (harness.provider_rewired) {
      const expected = constraint.kind === 'fixed' ? `claude-code-${constraint.family}` : null
      if (
        constraint.kind !== 'fixed' ||
        (harness.slug !== expected && harness.slug !== `${expected}-local`)
      ) {
        semanticError(
          `provider-rewired harness ${harness.slug} must be named claude-code-<fixed-family> or claude-code-<fixed-family>-local`
        )
      }
      if (harness.model_resolution.owner !== 'provider-wrapper') {
        semanticError(
          `provider-rewired harness ${harness.slug} must delegate model resolution to provider-wrapper`
        )
      }
    } else if (harness.model_resolution.owner === 'provider-wrapper') {
      semanticError(
        `non-rewired harness ${harness.slug} cannot delegate model resolution to provider-wrapper`
      )
    }
  }

  for (const adapter of registry.foreman_adapters) {
    if (adapter.harness !== null && !harnessesBySlug.has(adapter.harness)) {
      semanticError(`Foreman adapter ${adapter.slug} maps unknown harness ${adapter.harness}`)
    }
    if (adapter.production_dispatchable) {
      if (adapter.classification !== 'production' || adapter.harness === null) {
        semanticError(
          `production-dispatchable Foreman adapter ${adapter.slug} needs a production harness mapping`
        )
      }
      if (!adapter.provision_label) {
        semanticError(
          `production-dispatchable Foreman adapter ${adapter.slug} must provision its selector label`
        )
      }
    }
    if (adapter.classification === 'test-only') {
      if (adapter.production_dispatchable || adapter.provision_label) {
        semanticError(
          `test-only Foreman adapter ${adapter.slug} cannot dispatch or provision a public label`
        )
      }
    }
    if (adapter.provision_label && !adapter.production_dispatchable) {
      semanticError(
        `Foreman adapter ${adapter.slug} cannot provision a label unless it is production-dispatchable`
      )
    }
  }

  const mock = registry.foreman_adapters.find((adapter) => adapter.slug === 'mock')
  if (
    !mock ||
    mock.source_file !== 'mock.sh' ||
    mock.classification !== 'test-only' ||
    mock.harness !== null ||
    mock.production_dispatchable ||
    mock.provision_label
  ) {
    semanticError('mock must be a mapped file-only, test-only, non-provisionable Foreman adapter')
  }

  const claude = registry.foreman_adapters.find((adapter) => adapter.slug === 'claude')
  if (!claude || claude.harness !== 'claude-code' || claude.source_file !== 'claude.sh') {
    semanticError('legacy Foreman adapter claude must map claude.sh to harness claude-code')
  }
  if (
    !claude ||
    claude.classification !== 'production' ||
    !claude.production_dispatchable ||
    !claude.provision_label
  ) {
    semanticError('legacy Foreman adapter claude must be production-dispatchable and provisionable')
  }

  const minimax = registry.harnesses.find((harness) => harness.slug === 'claude-code-minimax')
  if (
    !familySlugs.has('minimax') ||
    !minimax ||
    minimax.family_constraint.kind !== 'fixed' ||
    minimax.family_constraint.family !== 'minimax' ||
    !minimax.provider_rewired
  ) {
    semanticError(
      'MiniMax must use family minimax and provider-rewired harness claude-code-minimax'
    )
  }

  // ── roles[] (specs/dev-flow-v2.md 'Roles and authority', #635) ──────────
  const WRITE_RESTRICTED_ROLES = new Set(['challenger', 'reviewer', 'integrator'])
  const REQUIRED_ROLE_SLUGS = [
    'orchestrator',
    'implementer',
    'challenger',
    'reviewer',
    'integrator'
  ]
  // The exact writes[] set each role must declare — verbatim from
  // specs/dev-flow-v2.md's 'Roles and authority' table. challenger/reviewer
  // are omitted (checked separately above: must be empty).
  const EXPECTED_ROLE_WRITES = {
    orchestrator: [
      'dispositions',
      'the adjudication record',
      'gh pr create --draft',
      'the PR body',
      'evidence and run-record comments',
      'gh pr ready'
    ],
    implementer: [
      'commits on the branch its dispatch names',
      'feature-branch round pushes through the round-push broker'
    ],
    integrator: [
      'the brokered Codex trigger comment',
      'brokered thread replies containing text supplied by the orchestrator'
    ]
  }
  const roleBySlug = new Map(registry.roles.map((role) => [role.slug, role]))

  for (const required of REQUIRED_ROLE_SLUGS) {
    if (!roleBySlug.has(required)) semanticError(`roles[] is missing required role ${required}`)
  }
  for (const slug of duplicateSlugs(registry.roles)) {
    semanticError(`duplicate role slug: ${slug}`)
  }
  for (const role of registry.roles) {
    if (role.slug === 'orchestrator') {
      if (role.result_schema !== null) {
        semanticError('role orchestrator returns no result and must have result_schema: null')
      }
    } else {
      // Bound to the role's OWN slug, not merely "non-null and some existing
      // file" — the latter would accept e.g. challenger.result_schema
      // pointing at result.implementer.schema.json, letting a payload with
      // no finding core satisfy the challenge stage's own role contract.
      const expected = `ai/schemas/result.${role.slug}.schema.json`
      if (role.result_schema !== expected) {
        semanticError(
          `role ${role.slug} must name its own result schema (${expected}), found ${role.result_schema}`
        )
      } else if (!fs.existsSync(path.join(REPO_ROOT, role.result_schema))) {
        // Defense in depth, not reachable via a registry-only mutation now
        // that the branch above pins the value to the role's own slug: every
        // enum member IS one of today's real files by construction, so this
        // only fires if a future change deletes/renames that file on disk
        // without updating the registry to match.
        semanticError(
          `role ${role.slug} names result_schema ${role.result_schema}, which does not exist`
        )
      }
    }
    // challenger and reviewer write nothing outside their own result:
    // writes must be empty. integrator is ALSO write-restricted (no ambient
    // writes) but not "no writes at all" — it is limited to its two brokered
    // actions, so its writes must be non-empty, same as orchestrator and
    // implementer's real, unrestricted write boundaries.
    const mustBeEmpty = role.slug === 'challenger' || role.slug === 'reviewer'
    if (mustBeEmpty && role.writes.length !== 0) {
      semanticError(`role ${role.slug} must declare no external writes (writes: [])`)
    }
    if (!mustBeEmpty && role.writes.length === 0) {
      semanticError(
        `role ${role.slug} must declare its permitted external writes (writes must be non-empty)`
      )
    }
    // The schema's enum bounds writes[] to the fixed vocabulary the anchor
    // spec's table uses at all, but a subset or a mixed-role write (e.g.
    // orchestrator declaring only "gh pr ready", or integrator borrowing
    // orchestrator's "the PR body") is still a false claim about that SPECIFIC
    // role's own authority — so the set for each non-empty-writes role must
    // match its own expected set exactly, not merely draw from the shared pool.
    const expectedWrites = EXPECTED_ROLE_WRITES[role.slug]
    if (expectedWrites && Array.isArray(role.writes)) {
      const actual = new Set(role.writes)
      const expected = new Set(expectedWrites)
      const missing = expectedWrites.filter((w) => !actual.has(w))
      const extra = role.writes.filter((w) => !expected.has(w))
      if (missing.length > 0 || extra.length > 0) {
        semanticError(
          `role ${role.slug} writes must exactly match its own expected set` +
            (missing.length > 0 ? `; missing: ${missing.join(', ')}` : '') +
            (extra.length > 0 ? `; unexpected: ${extra.join(', ')}` : '')
        )
      }
    }
  }

  // ── finders[] (docs/glossary.md 'finder', #635) ──────────────────────────
  const PRE_PR_STAGES = new Set(['challenge', 'review'])
  const ROLE_STAGE_AFFINITY = {
    challenger: 'challenge',
    reviewer: 'review',
    integrator: 'integration'
  }

  // Keep the schema readable by pinned Breakdown validators. It checks the
  // shape of each field (including taskfile-target), while kind selects which
  // fields must be present and non-null.
  const SURFACE_RAW_SHAPE = { 'local-cli': 'labelled-text', 'pr-cloud': 'github-review-json' }

  for (const slug of duplicateSlugs(registry.finders)) {
    semanticError(`duplicate finder slug: ${slug}`)
  }
  for (const finder of registry.finders) {
    const label = `finder ${finder.slug} (kind ${finder.kind})`
    for (const field of REQUIRED_FINDER_FIELDS[finder.kind]) {
      if (finder[field] == null) semanticError(`${label}: missing ${field}`)
    }
    if (finder.kind === 'agent' && finder.harness && finder.family) {
      checkHarness(label, finder.harness, finder.family, finder.role)
    }
    // Severity rules are ordered and the first match wins, so a second rule
    // with the same normalized match and anchor can never apply. uniqueItems
    // in the schema refuses only identical objects.
    const seenRules = new Set()
    for (const rule of finder.severity_map?.rules ?? []) {
      const match = rule.match.trim().toLowerCase()
      const key = JSON.stringify([match, rule.anchor])
      if (seenRules.has(key)) {
        semanticError(
          `${label}: severity_map repeats match ${JSON.stringify(match)} at anchor ${rule.anchor} — the first rule wins, so the later one can never apply`
        )
      }
      seenRules.add(key)
    }
    // Both checks below are ported from harmon-devkit's validator, because the
    // finding normalizer relies on them. A match that is a word-bounded prefix
    // of a later one has a hit at every line start where the later one has.
    const anywhereRules = (finder.severity_map?.rules ?? []).filter(
      (rule) => rule.anchor === 'anywhere'
    )
    for (let j = 1; j < anywhereRules.length; j++) {
      const later = String(anywhereRules[j].match).toLowerCase()
      for (let i = 0; i < j; i++) {
        const earlier = String(anywhereRules[i].match).toLowerCase()
        if (earlier === later) continue
        if (
          later.startsWith(earlier) &&
          (earlier.length === later.length || !/[a-z0-9]/.test(later[earlier.length]))
        ) {
          semanticError(
            `finder ${finder.slug} severity_map rule "${anywhereRules[i].match}" (${anywhereRules[i].priority}) at anchor anywhere shadows later rule "${anywhereRules[j].match}" (${anywhereRules[j].priority}) — the earlier match is a word-bounded prefix, so the later rule can never fire`
          )
        }
      }
    }
    // An earlier anywhere rule also shadows a later leading-token rule. The
    // reverse order is fine: leading-token needs the exact first token, so the
    // anywhere rule still applies to every other occurrence.
    const allRules = finder.severity_map?.rules ?? []
    for (let j = 1; j < allRules.length; j++) {
      for (let i = 0; i < j; i++) {
        if (allRules[i].anchor === allRules[j].anchor) continue
        if (allRules[i].anchor !== 'anywhere' || allRules[j].anchor !== 'leading-token') continue
        const earlier = String(allRules[i].match).toLowerCase()
        const later = String(allRules[j].match).toLowerCase()
        if (
          later.startsWith(earlier) &&
          (earlier.length === later.length || !/[a-z0-9]/.test(later[earlier.length]))
        ) {
          semanticError(
            `finder ${finder.slug} severity_map rule "${allRules[i].match}" (${allRules[i].priority}) at anchor ${allRules[i].anchor} shadows later rule "${allRules[j].match}" (${allRules[j].priority}) at anchor ${allRules[j].anchor} — the earlier anywhere match fires first at any line start`
          )
        }
      }
    }
    if ((finder.kind === 'agent' || finder.kind === 'cli') && finder.role === 'integrator') {
      semanticError(`${label}: role must be challenger or reviewer`)
    }
    if (finder.kind === 'cli' && finder.surface !== 'local-cli') {
      semanticError(`${label}: surface must be local-cli`)
    }
    if (finder.kind === 'pr' && finder.surface !== 'pr-cloud') {
      semanticError(`${label}: surface must be pr-cloud`)
    }
    const shape = SURFACE_RAW_SHAPE[finder.surface]
    if (shape && finder.raw_shape !== shape) {
      semanticError(`${label}: surface ${finder.surface} requires raw_shape ${shape}`)
    }
    if (finder.surface === 'pr-cloud') {
      if (finder.stages.some((stage) => PRE_PR_STAGES.has(stage))) {
        semanticError(
          `finder ${finder.slug} has surface pr-cloud but is configured for a pre-PR stage (${finder.stages.filter((s) => PRE_PR_STAGES.has(s)).join(', ')}) — a PR-only finder cannot serve a stage that runs before a PR exists`
        )
      }
      if (finder.invocation != null) {
        semanticError(
          `finder ${finder.slug} has surface pr-cloud but declares an invocation — pr-cloud finders are collected, never invoked`
        )
      }
    } else if (finder.surface === 'local-cli') {
      if (finder.collection != null) {
        semanticError(
          `finder ${finder.slug} has surface local-cli but declares a collection protocol — local-cli finders are invoked, never collected`
        )
      }
    }
    if (
      finder.kind !== 'pr' &&
      (finder.trusted_actor_id !== null || finder.trusted_actor_login !== null)
    ) {
      semanticError(`${label}: trusted_actor_id and trusted_actor_login must both be null`)
    }
    if ((finder.trusted_actor_id === null) !== (finder.trusted_actor_login === null)) {
      semanticError(
        `finder ${finder.slug} must set trusted_actor_id and trusted_actor_login together (both null or both present)`
      )
    }
    // A pre-PR confidence stage (challenge/review) has no "collected,
    // role-less" concept the way integration's codex-cloud does — the ONLY
    // way to produce evidence for those stages in this contract is a real
    // challenger/reviewer dispatch returning its own enveloped result, so a
    // finder configured for one must declare that role. Without this, a
    // role:null finder skipped every role/schema/stage-affinity check below
    // entirely (they all live inside `if (finder.role !== null)`) and could
    // be selected for a confidence stage with no schema-bound contract at
    // all — the reverse half of role dispatch (finder -> role), unchecked.
    if (finder.role === null && finder.stages.some((stage) => PRE_PR_STAGES.has(stage))) {
      semanticError(
        `finder ${finder.slug} serves a pre-PR confidence stage (${finder.stages.filter((s) => PRE_PR_STAGES.has(s)).join(', ')}) but declares no role — challenge/review has no collected, role-less finder concept; every such finder must be a real challenger or reviewer dispatch`
      )
    }
    // Digits-only shape, checked here rather than a schema `pattern`: the
    // breakdown skill's independent, more restrictive schema-subset engine
    // (for validating a fetched remote repo's registry) only permits a fixed,
    // pre-vetted allowlist of pattern strings, and a GitHub actor id has no
    // fixed enum to fall back on the way result_schema/role do.
    if (
      typeof finder.trusted_actor_id === 'string' &&
      !/^[1-9][0-9]*$/.test(finder.trusted_actor_id)
    ) {
      semanticError(
        `finder ${finder.slug} trusted_actor_id must be a digits-only GitHub actor id: ${finder.trusted_actor_id}`
      )
    }
    if (finder.role === null) {
      // The converse of the "own result_schema" binding below: a role-less
      // finder (a collected review product, never its own enveloped result —
      // see the field's own description) has no role to derive an expected
      // result_schema from, so it must declare none either. Without this, a
      // finder could claim role:null (skipping every role check below)
      // while still naming a real result_schema, an internally contradictory
      // pair no check caught.
      if (finder.result_schema !== null) {
        semanticError(
          `finder ${finder.slug} declares role null but names result_schema ${finder.result_schema} — a role-less finder has no role to derive an expected schema from and must declare result_schema null too`
        )
      }
    } else {
      const role = roleBySlug.get(finder.role)
      if (!role) {
        semanticError(`finder ${finder.slug} names unknown role ${finder.role}`)
      } else {
        if (finder.result_schema !== role.result_schema) {
          semanticError(
            `finder ${finder.slug} declares role ${finder.role} but result_schema ${finder.result_schema} does not match that role's own result_schema ${role.result_schema}`
          )
        }
        const requiredStage = ROLE_STAGE_AFFINITY[finder.role]
        if (requiredStage && finder.stages.some((stage) => stage !== requiredStage)) {
          semanticError(
            `finder ${finder.slug} declares role ${finder.role} but is configured for a stage outside that role's own affinity (${finder.stages.join(', ')}, expected only ${requiredStage})`
          )
        }
      }
    }
  }

  // ── trusted_orchestrator_actor_ids (#741; specs/dev-flow-v2.md 'Evidence')
  // The structural schema already binds the shape (array, minItems 1,
  // uniqueItems, integer items). Two things it cannot say: the >= 1 bound
  // (no `minimum` — the breakdown skill's restrictive schema-subset engine
  // for fetched remote registries does not support it, and a 0/negative id
  // is not a GitHub actor), and DISTINCTNESS from finder identities — the
  // allowlist authenticates run records and evidence comments, a finder's
  // trusted_actor_id authenticates that bot's findings, and one id must
  // never serve both: a review bot listed here could vouch for a forged run
  // record. Absence is schema-legal (a consumer registry predating the field
  // still validates) and is instead fail-closed by every consumer at the
  // registry revision in effect for a write — see the schema's own
  // description and ai/schemas/README.md 'Trust'.
  if (Object.hasOwn(registry, 'trusted_orchestrator_actor_ids')) {
    const finderIds = new Map(
      registry.finders
        .filter((finder) => typeof finder.trusted_actor_id === 'string')
        .map((finder) => [finder.trusted_actor_id, finder.slug])
    )
    for (const id of registry.trusted_orchestrator_actor_ids) {
      if (!Number.isInteger(id) || id < 1) {
        semanticError(
          `trusted_orchestrator_actor_ids entry ${JSON.stringify(id)} must be a positive integer GitHub actor id`
        )
        continue
      }
      const finderSlug = finderIds.get(String(id))
      if (finderSlug) {
        semanticError(
          `trusted_orchestrator_actor_ids entry ${id} is finder ${finderSlug}'s own trusted_actor_id — a finder identity vouches for findings, never for a run record, and the two allowlists must stay distinct`
        )
      }
    }
  }

  // ── model tiers (specs/dev-flow-v2.md 'Model strata live in registry
  // inventory', #635) — group every model by (family, tier); a rung with more
  // than one model needs exactly one default, a singleton rung needs none. ──
  for (const family of registry.families) {
    const rungs = new Map()
    for (const model of family.models) {
      // `local` is the deprecated spelling of the `micro` rung: one rung.
      const key = canonicalTier(model.tier)
      const rung = rungs.get(key) ?? []
      rung.push(model)
      rungs.set(key, rung)
    }
    for (const [tier, models] of rungs) {
      const defaults = models.filter((model) => model.default === true)
      if (models.length > 1 && defaults.length === 0) {
        semanticError(
          `family ${family.slug} has ${models.length} models at tier ${tier} (${models.map((m) => m.slug).join(', ')}) and none is marked default`
        )
      } else if (defaults.length > 1) {
        semanticError(
          `family ${family.slug} has ${defaults.length} default models at tier ${tier} (${defaults.map((m) => m.slug).join(', ')}) — at most one may be default`
        )
      }
    }
  }

  // ── reasoning efforts (#1516) — one registry-wide ladder in canonical
  // order; each harness and version draws its accepted efforts from it, in ladder order.
  const EFFORT_ORDER = ['minimal', 'low', 'medium', 'high', 'xhigh', 'max', 'ultra']
  const ladderRank = (ladder) => ladder.map((effort) => EFFORT_ORDER.indexOf(effort))
  const ascending = (ranks) => ranks.every((rank, index) => index === 0 || rank > ranks[index - 1])
  if (!ascending(ladderRank(registry.effort_ladder))) {
    semanticError(
      `effort_ladder ${JSON.stringify(registry.effort_ladder)} is out of order — it must follow ${EFFORT_ORDER.join(' < ')}`
    )
  }
  function checkEfforts(where, efforts) {
    const outside = efforts.filter((effort) => !registry.effort_ladder.includes(effort))
    if (outside.length > 0) {
      semanticError(
        `${where} declares effort(s) ${outside.join(', ')} that are not on effort_ladder`
      )
    } else if (!ascending(ladderRank(efforts))) {
      semanticError(`${where} efforts ${JSON.stringify(efforts)} are out of ladder order`)
    }
  }
  for (const harness of registry.harnesses) {
    checkEfforts(`harness ${harness.slug}`, harness.efforts)
  }

  // ── model lines and versions (#1516) — a model entry is a LINE whose slug
  // never embeds a version; its releases live in `versions`, newest first.
  // The policy readers reason about `models[].tier` per line, so the line
  // needs at least one current version. All current versions take the line
  // tier. Only retired versions may carry a historical override.
  const VERSION_SLUG = /^[a-z0-9]+(?:[.-][a-z0-9]+)*$/
  // A segment that is a bare number, or a single letter plus a number
  // (`5`, `v4`, `k3`), is a version, not a product word.
  const VERSION_SEGMENT = /^[a-z]?[0-9]+$/
  // Version order (newest first): split each slug into components on `.`
  // and `-` and compare them left to right. Two numeric components compare
  // as numbers (`3.10` is newer than `3.9`); any other pair compares as
  // strings by code point. A slug that runs out of components first is the
  // older one (`3` before `3.1`). Returns > 0 when `a` is newer than `b`.
  const compareVersions = (a, b) => {
    const left = a.split(/[.-]/)
    const right = b.split(/[.-]/)
    for (let index = 0; index < Math.max(left.length, right.length); index++) {
      if (index >= left.length) return -1
      if (index >= right.length) return 1
      const [x, y] = [left[index], right[index]]
      if (/^[0-9]+$/.test(x) && /^[0-9]+$/.test(y)) {
        if (Number(x) !== Number(y)) return Number(x) - Number(y)
      } else if (x !== y) {
        return x < y ? -1 : 1
      }
    }
    return 0
  }
  for (const family of registry.families) {
    for (const model of family.models) {
      const where = `family ${family.slug} model line ${model.slug}`
      const embedded = model.slug.split('-').find((segment) => VERSION_SEGMENT.test(segment))
      if (embedded) {
        semanticError(
          `${where} embeds a version in its slug (segment ${embedded}) — name the line, and record the version in versions[]`
        )
      }
      for (const version of model.versions) {
        if (!VERSION_SLUG.test(version.slug)) {
          semanticError(
            `${where} version slug ${JSON.stringify(version.slug)} must be lowercase alphanumeric segments separated by . or -`
          )
        }
      }
      const seen = new Set()
      for (const version of model.versions) {
        if (seen.has(version.slug))
          semanticError(`${where} has duplicate version slug: ${version.slug}`)
        seen.add(version.slug)
      }
      if (model.versions.every((version) => VERSION_SLUG.test(version.slug))) {
        for (let index = 1; index < model.versions.length; index++) {
          const [newer, older] = [model.versions[index - 1].slug, model.versions[index].slug]
          if (compareVersions(newer, older) <= 0) {
            semanticError(
              `${where} lists version ${older} after ${newer} — versions must be newest first`
            )
          }
        }
      }
      const current = model.versions.filter((version) => version.status === 'current')
      // A line may keep several versions current: work is done with more than
      // one release of a line at a time, and each must stay recordable and
      // usable (#2222). At least one is required, and the newest listed
      // version is current, so a line never leads with a historical release.
      if (current.length === 0) {
        semanticError(`${where} has 0 current versions — at least one is required`)
      } else if (model.versions[0] !== current[0]) {
        semanticError(
          `${where} lists current version ${current[0].slug} after ${model.versions[0].slug} — versions are newest first and a current one leads`
        )
      }
      for (const version of model.versions) {
        const release = `${where} version ${version.slug}`
        if ((version.retired === true) !== (version.status === 'retired')) {
          semanticError(`${release} requires "retired": true exactly when status is retired`)
        }
        if (version.efforts) checkEfforts(release, version.efforts)
        if (version.default_effort) {
          if (!registry.effort_ladder.includes(version.default_effort)) {
            semanticError(`${release} default_effort is not on effort_ladder`)
          } else if (version.efforts && !version.efforts.includes(version.default_effort)) {
            semanticError(`${release} default_effort must be in efforts`)
          }
        }
        if (version.status !== 'retired' && Object.hasOwn(version, 'tier')) {
          semanticError(
            `${where} ${version.status} version ${version.slug} overrides the line tier — only a retired version may carry its own tier; every current version takes the line tier`
          )
        }
      }
    }
  }

  // ── harness write-restriction (specs/dev-flow-v2.md 'Write boundaries are
  // enforced capabilities', #635): a harness cannot be trusted to dispatch a
  // write-restricted role unless it can deny ambient writes. ──────────────
  for (const harness of registry.harnesses) {
    if (!harness.can_restrict_writes) {
      const restricted = harness.roles.filter((role) => WRITE_RESTRICTED_ROLES.has(role))
      if (restricted.length > 0) {
        semanticError(
          `harness ${harness.slug} declares role(s) ${restricted.join(', ')} but can_restrict_writes is false — a harness that cannot deny ambient writes must not dispatch a write-restricted role`
        )
      }
    }
  }
}

if (errors.length > 0) {
  for (const error of errors) console.error(`FAIL: ${error}`)
  // Legacy rows fail structural validation, so guard each array on this path.
  const rows = (value) => (Array.isArray(value) ? value : [])
  const hasLegacyVersion = rows(registry?.families).some((family) =>
    rows(family?.models).some((model) =>
      rows(model?.versions).some(
        (version) => typeof version?.retired === 'boolean' && !Object.hasOwn(version, 'status')
      )
    )
  )
  if (hasLegacyVersion) {
    console.error(
      'For legacy versions, replace "retired": false with "status": "current". For "retired": true, add "status": "retired" and keep "retired": true for pinned skills.'
    )
  }
  process.exit(1)
}

console.log(
  `agent registry OK: ${registry.families.length} families, ${registry.harnesses.length} harnesses, ${registry.foreman_adapters.length} Foreman adapters`
)
