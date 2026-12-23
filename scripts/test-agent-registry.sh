#!/usr/bin/env bash
# test-agent-registry.sh — schema-check the registry and exercise semantic guards.
set -euo pipefail

repo="$(git rev-parse --show-toplevel)"
cd "$repo"

registry="${1:-agent-registry.json}"
schema="${2:-agent-registry.schema.json}"
validator="scripts/validate-agent-registry.mjs"

fail() {
    echo "TEST FAIL: $*" >&2
    exit 1
}

for required in "$registry" "$schema" "$validator"; do
    [ -f "$required" ] || fail "missing required registry asset: $required"
done
command -v node >/dev/null 2>&1 || fail "node is required to validate the agent registry"

node "$validator" "$registry" "$schema"

test_tmp="$(mktemp -d)"
trap 'rm -rf "$test_tmp"' EXIT
mutated="${test_tmp}/agent-registry.json"
mutated_schema="${test_tmp}/agent-registry.schema.json"

gate_asset=".claude/skills/integrate/assets/trusted-registry.sh"
policy_reader=".claude/skills/dev-flow-support/assets/devflow-policy.mjs"
if [ -f "$gate_asset" ] && [ -f "$policy_reader" ]; then
    command -v jq >/dev/null 2>&1 || fail "jq is required to resolve integration finders"
    command -v node >/dev/null 2>&1 || fail "node is required to resolve integration finders"
    # shellcheck source=/dev/null
    source "$gate_asset"

    check_policy_finders() {
        local policy="$1" registry_file="$2" slugs="${test_tmp}/finders"
        node --input-type=module - "$policy_reader" "$policy" >"${test_tmp}/resolved.json" <<'NODE' || return 2
import { resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
const { readBranchPolicy, resolvePolicy } = await import(pathToFileURL(resolve(process.argv[2])))
console.log(JSON.stringify(resolvePolicy(readBranchPolicy(process.argv[3]))))
NODE
        jq -er '.stages.integration.finders | if type == "array" then .[] else error("invalid finders") end' \
            "${test_tmp}/resolved.json" >"$slugs" || {
                # jq -e returns 4 for an empty array; distinguish it from invalid output.
                jq -e '.stages.integration.finders == []' "${test_tmp}/resolved.json" >/dev/null || return 2
            }
        if [ ! -s "$slugs" ]; then
            echo "SKIP: the integration policy names no finders"
            return 0
        fi
        while IFS= read -r slug; do
            resolve_finder_profile "$registry_file" "$slug" "${test_tmp}/profile.json" || return 1
        done <"$slugs"
        echo "PASS: all policy-named integration finders resolve through the gate"
    }

    check_policy_finders .devflow.toml "$registry" || fail "policy-named finder failed gate resolution"
    # Preserve the effective list for the existing registry mutations.
    cp "${test_tmp}/finders" "${test_tmp}/real-finders"
    while IFS= read -r slug; do
        for mutation in null-actor missing-mechanism; do
            node --input-type=module - "$registry" "$mutated" "$slug" "$mutation" <<'NODE' || fail "could not construct $mutation registry fixture"
import { readFileSync, writeFileSync } from 'node:fs'
const [input, output, slug, mutation] = process.argv.slice(2)
const registry = JSON.parse(readFileSync(input, 'utf8'))
const finder = registry.finders.find((entry) => entry.slug === slug)
if (mutation === 'null-actor') finder.trusted_actor_id = null
else delete finder.collection.trigger.mechanism
writeFileSync(output, JSON.stringify(registry))
NODE
            if resolve_finder_profile "$mutated" "$slug" "${test_tmp}/profile.json" >/dev/null 2>&1; then
                fail "policy-named finder $slug passed gate resolution with $mutation"
            fi
            echo "PASS: $slug fails gate resolution with $mutation"
        done
    done <"${test_tmp}/real-finders"

    # Self-contained policies exercise the reader without depending on the
    # consumer's table order or unrelated policy choices.
    cat >"${test_tmp}/base.toml" <<'TOML' || fail "could not construct fixture policy"
schema_version = 2
default_rigor = "standard"
default_strategy = "plan"
rigor_order = ["cursory", "light", "standard", "thorough", "deep", "forensic"]
tier_order = ["micro", "economy", "standard", "frontier", "apex"]
[rigor.standard]
rounds = "standard"
breadth = "standard"
orchestrator_tier = "frontier"
implementer_tier = "standard"
challenger_tier = "frontier"
reviewer_tier = "standard"
integrator_tier = "economy"
tier_escalation = true
[rounds.standard]
challenge = 0
review = 0
integration = 0
remediation = 4
min_rounds = 1
wall_clock_min = 720
[breadth.standard]
max_agent_runs = 6
max_parallel_agents = 3
[gates]
round_code = "verify"
round_docs = "check"
secret_scan = "security:secrets"
pre_pr = "security"
docs_only_paths = ["docs/**"]
[convergence]
converged = { all = [{ predicate = "no_gating_findings" }] }
diverging = { any = [{ predicate = "repeat_after_fix" }] }
[role.orchestrator]
families = ["gpt", "claude"]
tier = "frontier"
[role.implementer]
families = ["gpt", "claude"]
tier = "standard"
[role.challenger]
families = ["gpt", "claude"]
tier = "frontier"
[role.reviewer]
families = ["gpt", "claude"]
tier = "standard"
[role.integrator]
families = ["gpt", "claude"]
tier = "economy"
[strategy.plan]
topology = "single-agent"
planning = "explicit"
delegation = "optional"
human_gates = []
TOML
    for fixture in absent empty entry; do
        cp "${test_tmp}/base.toml" "${test_tmp}/${fixture}.toml" || fail "could not construct $fixture policy"
        printf '\n[stage.integration]\n' >>"${test_tmp}/${fixture}.toml" || fail "could not construct $fixture policy"
    done
    printf 'finders = []\n' >>"${test_tmp}/empty.toml" || fail "could not construct empty policy"
    printf 'finder = [{ id = "codex-cloud" }]\n' >>"${test_tmp}/entry.toml" || fail "could not construct entry policy"
    for fixture in absent empty entry; do
        reason="$(
            node --input-type=module - "$policy_reader" "${test_tmp}/${fixture}.toml" "$registry" <<'NODE'
import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { pathToFileURL } from 'node:url'
try {
  const { readBranchPolicy, resolvePolicy, crossValidate } = await import(pathToFileURL(resolve(process.argv[2])))
  const policy = resolvePolicy(readBranchPolicy(process.argv[3]))
  const registry = JSON.parse(readFileSync(process.argv[4], 'utf8'))
  const errors = crossValidate(policy, registry, new Set(['verify', 'check', 'security:secrets', 'security']))
  if (errors.length) throw new Error(errors.join('; '))
} catch (error) {
  console.log(error.message)
  process.exitCode = 1
}
NODE
        )" || fail "fixture $fixture is not a valid policy: $reason"
    done
    node --input-type=module - "$registry" "$mutated" <<'NODE' || fail "could not construct null actor fixture"
import { readFileSync, writeFileSync } from 'node:fs'
const [registryPath, mutatedPath] = process.argv.slice(2)
const registry = JSON.parse(readFileSync(registryPath, 'utf8'))
registry.finders.find((entry) => entry.slug === 'codex-cloud').trusted_actor_id = null
writeFileSync(mutatedPath, JSON.stringify(registry))
NODE
    for fixture in empty absent; do
        output="$(check_policy_finders "${test_tmp}/${fixture}.toml" "$registry")" || fail "$fixture policy failed"
        [ "$output" = "SKIP: the integration policy names no finders" ] || fail "$fixture policy did not skip"
        echo "PASS: $fixture integration policy reports no finders"
    done
    entry_status=0
    check_policy_finders "${test_tmp}/entry.toml" "$mutated" >/dev/null 2>&1 || entry_status=$?
    [ "$entry_status" -ne 0 ] || fail "finder entry passed gate resolution with null actor"
    [ "$entry_status" -eq 1 ] || fail "finder entry policy reader failed"
    check_policy_finders "${test_tmp}/entry.toml" "$registry" >/dev/null || fail "finder entry failed with real registry"
    echo "PASS: finder entry resolves and rejects a null actor"
else
    echo "SKIP: integrate gate or policy reader is not vendored"
fi

# Exercise the pinned breakdown module itself, with transport responses supplied
# from this checkout. Consumers without synced breakdown assets skip at runtime.
breakdown_asset=".agents/skills/breakdown/assets/discover-label-vocabulary.mjs"
if [ ! -f "$breakdown_asset" ]; then
    breakdown_asset=".claude/skills/breakdown/assets/discover-label-vocabulary.mjs"
fi
if [ -f "$breakdown_asset" ]; then
    node --input-type=module - "$breakdown_asset" "$registry" "$schema" \
        >"${test_tmp}/breakdown.json" <<'NODE' || fail "pinned breakdown rejected this checkout's registries"
import assert from 'node:assert/strict'
import childProcess from 'node:child_process'
import { readFileSync } from 'node:fs'
import { syncBuiltinESMExports } from 'node:module'
import { resolve } from 'node:path'
import { pathToFileURL } from 'node:url'

const [asset, registry, schema] = process.argv.slice(2)
const files = new Map([
  ['agent-registry.json', registry],
  ['agent-registry.schema.json', schema],
  ['label-registry.json', 'label-registry.json'],
  ['label-registry.schema.json', 'label-registry.schema.json']
])
const fetched = new Set()
const commit = '1'.repeat(40)
const api = 'repos/fixture/registry'
const originalExecFileSync = childProcess.execFileSync
childProcess.execFileSync = (command, args) => {
  if (command.endsWith('/triage-apply.sh')) {
    assert.deepEqual(args, ['classification-axes', '--repo', 'fixture/registry'])
    return JSON.stringify({
      owner_type: 'User', storage: 'label', required: [],
      axes: Object.fromEntries(['impact', 'risk', 'complexity'].map(
        (axis) => [axis, { provisioned: false, values: [] }]
      ))
    })
  }
  assert.equal(command, 'gh', 'unexpected subprocess in pinned discovery')
  assert.equal(args[0], 'api')
  const endpoint = args.find((argument) => argument.startsWith(`${api}/`) || argument === api)
  if (endpoint === api) return JSON.stringify({ default_branch: 'main', owner: { type: 'User' } })
  if (endpoint === `${api}/branches/main`) return JSON.stringify({ commit: { sha: commit } })
  if (endpoint === `${api}/git/trees/${commit}`) {
    return JSON.stringify({ truncated: false, tree: [...files.keys()].map((path) => ({ path })) })
  }
  if (endpoint === `${api}/labels`) return '[[]]'
  const file = endpoint?.slice(`${api}/contents/`.length)
  assert.equal(endpoint, `${api}/contents/${file}`)
  assert.ok(files.has(file), `unexpected file fetch: ${file}`)
  assert.ok(args.includes(`ref=${commit}`), 'registry fetch must use the captured commit')
  fetched.add(file)
  return JSON.stringify({ type: 'file', encoding: 'base64',
    content: readFileSync(files.get(file)).toString('base64') })
}
syncBuiltinESMExports()
process.argv = [process.execPath, resolve(asset), '--repo', 'fixture/registry']
try {
  await import(pathToFileURL(resolve(asset)).href)
  assert.deepEqual(fetched, new Set(files.keys()), 'discovery must validate both local registries')
} finally {
  childProcess.execFileSync = originalExecFileSync
  syncBuiltinESMExports()
}
NODE
    echo "PASS: pinned breakdown accepts this checkout's registries without labels.suggest"
else
    echo "SKIP: pinned breakdown asset is not vendored"
fi

# Flat finder schema and cross-record model constraints. Exercise the actual
# validator for each mutation, with a valid control for optional fields.
node --input-type=module - "$registry" "$mutated" "$validator" "$schema" <<'NODE'
import assert from 'node:assert/strict'
import { execFileSync, spawnSync } from 'node:child_process'
import { readFileSync, writeFileSync } from 'node:fs'

const [source, file, validator, schema] = process.argv.slice(2)
const base = JSON.parse(readFileSync(source, 'utf8'))
const cli = base.finders.find((finder) => finder.kind === 'cli')
const pr = base.finders.find((finder) => finder.kind === 'pr')
const agent = {
  kind: 'agent', slug: 'agent-check', display_name: 'Agent check',
  role: cli.role, stages: cli.stages, result_schema: cli.result_schema,
  harness: 'codex-cli', family: 'gpt', prompt_file: 'docs/review-guidelines.md',
  trusted_actor_id: null, trusted_actor_login: null
}
function check(change, expected) {
  const registry = structuredClone(base)
  const line = registry.families.find((f) => f.slug === 'gpt').models[0]
  // Keep optional-field tests independent of future inventory additions.
  line.versions = [{ slug: '1', display_name: 'Fixture 1', status: 'current' }]
  // The agent fixture's harness runs its role, whatever roles this project set.
  const harness = registry.harnesses.find((entry) => entry.slug === agent.harness)
  harness.can_restrict_writes = true
  harness.roles = [...new Set([...harness.roles, agent.role])]
  change(registry, line, line.versions[0])
  writeFileSync(file, JSON.stringify(registry))
  const result = spawnSync(process.execPath, [validator, file, schema], { encoding: 'utf8' })
  assert.equal(result.status, expected ? 1 : 0, expected || result.stderr)
  if (expected) assert.ok(result.stderr.includes(expected), `expected ${expected}: ${result.stderr}`)
}
function withFinder(finder, expected) {
  check((registry) => {
    registry.finders = registry.finders.filter((entry) => entry.slug !== finder.slug)
    registry.finders.push(finder)
  }, expected)
}
for (const [finder, required] of [
  [cli, ['normalizer', 'invocation', 'raw_shape', 'severity_map']],
  [pr, ['collection', 'raw_shape', 'severity_map']],
  [agent, ['harness', 'family', 'prompt_file']]
]) {
  withFinder(finder)
  for (const key of ['kind', 'trusted_actor_id', 'trusted_actor_login', 'role', ...required]) {
    const copy = { ...finder }
    delete copy[key]
    withFinder(copy, required.includes(key) ? `missing ${key}` : `missing required property ${key}`)
  }
  if (finder.kind !== 'pr') {
    withFinder({ ...finder, role: null }, 'missing role')
    withFinder({ ...finder, role: 'integrator' }, 'role must be challenger or reviewer')
    withFinder(
      { ...finder, trusted_actor_id: '123', trusted_actor_login: 'remote-bot' },
      'trusted_actor_id and trusted_actor_login must both be null'
    )
  }
}
withFinder({ ...agent, harness: 'unknown-cli' }, 'references unknown harness unknown-cli')
withFinder({ ...agent, family: 'claude' }, 'harness codex-cli, which is fixed to family gpt')
withFinder({ ...agent, family: 'unknown-family' }, 'references unknown family unknown-family')
withFinder({ ...agent, harness: 'opencode', family: 'unknown-family' }, 'references unknown family unknown-family')
// A broker harness accepts any registered family, but only the roles it
// supports. The copy sets those roles, so a project may give opencode others.
for (const supported of [true, false]) {
  check((registry) => {
    const broker = registry.harnesses.find((harness) => harness.slug === 'opencode')
    broker.can_restrict_writes = true
    broker.roles = supported ? ['implementer', agent.role] : ['implementer']
    registry.finders = [{ ...agent, harness: 'opencode', family: 'claude' }]
  }, supported ? undefined : `does not support role ${agent.role}`)
}
const rule = (match, priority, anchor = 'anywhere') => ({ match, priority, anchor })
for (const [rules, expected] of [
  [[rule('P1', 'P1'), rule('P1', 'P2')], 'severity_map repeats match "p1" at anchor anywhere'],
  [[rule('P1', 'P1'), rule('p1', 'P1')], 'severity_map repeats match "p1" at anchor anywhere'],
  // Neither padding nor another anchor is a repeat: the reader keeps both apart.
  [[rule('P1', 'P1'), rule(' P1 ', 'P3'), rule('P1', 'P2', 'leading-token')]],
  // A later match that starts with an earlier one as a whole word is hidden.
  [[rule('issue', 'P1'), rule('Issue found', 'P2')], 'hides later rule "Issue found" (P2)'],
  [[rule('issue', 'P1'), rule('issues found', 'P2')]],
  // A leading-token rule hides nothing: the later match may stand elsewhere.
  [[rule('issue', 'P1', 'leading-token'), rule('issue found', 'P2')]],
  // So is one that does after leading markup: the Claude rules, last two swapped.
  [
    [rule('P0', 'P0'), rule('P1', 'P1'), rule('P2', 'P2'), rule('P3', 'P2'), rule('**P3', 'P3')],
    'rule "P3" (P2) hides later rule "**P3" (P3)'
  ]
]) {
  withFinder({ ...pr, severity_map: { default: 'P2', rules } }, expected)
}
withFinder({ ...cli, kind: 'script' }, 'must be one of')
withFinder({ ...cli, surface: 'pr-cloud' }, 'surface must be local-cli')
withFinder({ ...pr, surface: 'local-cli' }, 'surface must be pr-cloud')
withFinder({ ...cli, raw_shape: pr.raw_shape }, 'requires raw_shape labelled-text')
withFinder({ ...pr, raw_shape: cli.raw_shape }, 'requires raw_shape github-review-json')
withFinder({ ...pr, trusted_actor_id: null, trusted_actor_login: null }, 'missing trusted_actor_id')
withFinder({ ...cli, invocation: null }, 'missing invocation')
withFinder({ ...pr, collection: null }, 'missing collection')
for (const [key, value, reason] of [
  ['unknown-cli', 'id', 'unknown harness'],
  ['claude-code', 'id', 'fixed to family claude'],
  ...['', '  ', ' id ', 1].map((value) => ['codex-cli', value, 'must be a non-empty string'])
]) {
  check((registry, line) => { line.cli_ids = { [key]: value } }, reason)
}
for (const harness of ['opencode', 'pi']) {
  check((registry, line) => {
    line.cli_ids = { opencode: 'shared-id' }
    registry.families.find((f) => f.slug === 'claude').models[0].cli_ids = { [harness]: 'shared-id' }
  }, 'CLI id shared-id is shared by')
}
check((registry, line) => { line.cli_ids = { opencode: 'one-line', pi: 'one-line' } })
const mirrorError = 'requires "retired": true exactly when status is retired'
for (const [fields, reason] of [
  [{ retired: false }],
  [{ retired: true }, mirrorError],
  [{ retired: 'false' }, 'expected boolean'],
  [{ status: 'past' }, 'must be one of'],
  [{ efforts: ['high', 'low'] }, 'out of ladder order'],
  [{ efforts: ['high', 'high'] }, 'items must be unique'],
  [{ efforts: ['turbo'] }, 'must be one of'],
  [{ efforts: ['low'], default_effort: 'high' }, 'default_effort must be in efforts'],
  [{ efforts: ['low', 'high'] }],
  [{ default_effort: 'high' }],
  [{ efforts: ['low', 'high'], default_effort: 'high' }]
]) {
  check((registry, line, version) => Object.assign(version, fields), reason)
}
check((registry, line) => {
  line.versions = [
    { slug: '2', display_name: 'Newer', status: 'superseded' },
    { slug: '1', display_name: 'Older', status: 'current' }
  ]
}, 'a current one leads')
check((registry, line, version) => { delete version.status }, 'missing required property status')
for (const [retired, guidance] of [
  [false, 'replace "retired": false with "status": "current"'],
  [true, 'add "status": "retired" and keep "retired": true']
]) {
  check((registry, line, version) => {
    delete version.status
    version.retired = retired
  }, guidance)
}
for (const [status, retired, reason] of [
  ['retired', undefined, mirrorError],
  ['retired', true],
  ['retired', false, mirrorError],
  ['superseded', undefined],
  ['superseded', false],
  ['superseded', true, mirrorError]
]) {
  check((registry, line) => {
    line.versions.push({ slug: '0', display_name: 'Older', status, retired })
  }, reason)
}
for (const [fields, detail] of [
  [{ efforts: ['minimal'] }, 'declares effort(s) minimal that are not on effort_ladder'],
  [{ default_effort: 'minimal' }, 'default_effort is not on effort_ladder']
]) {
  check((registry, line, version) => {
    registry.effort_ladder = registry.effort_ladder.filter((e) => e !== 'minimal')
    for (const harness of registry.harnesses) {
      harness.efforts = harness.efforts.filter((e) => e !== 'minimal')
    }
    for (const family of registry.families) {
      for (const model of family.models) {
        for (const release of model.versions) {
          if (release.efforts) {
            release.efforts = release.efforts.filter((e) => e !== 'minimal')
          }
          if (release.default_effort === 'minimal') {
            delete release.default_effort
          }
        }
      }
    }
    Object.assign(version, fields)
  }, `family gpt model line ${base.families.find((f) => f.slug === 'gpt').models[0].slug} version 1 ${detail}`)
}
// A slug may be current on one line and historical on another. Reversing
// those lines must preserve one neutral label and both statuses in the docs.
const registry = structuredClone(base)
const family = registry.families.find((entry) => entry.slug === 'gpt')
const lines = family.models
const renderer = 'scripts/agent-registry-labels.mjs'
const [first, second] = lines
const version = (slug, status) => ({ slug, display_name: slug, status, retired: status === 'retired' })
first.versions = [
  version('99.4', 'current'), version('99.3', 'superseded'),
  version('99.2', 'retired'), version('99.1', 'superseded')
]
second.versions = [version('99.3', 'current')]
const render = (mode) => execFileSync(process.execPath, [renderer, mode, file], { encoding: 'utf8' })
for (const order of [lines, [...lines].reverse()]) {
  family.models = order
  writeFileSync(file, JSON.stringify(registry))
  const docs = render('docs-tables')
  assert.ok(docs.includes(`\`${first.slug}\` 99.4 (current), 99.3 (superseded), 99.2 (retired), 99.1 (superseded)`))
  assert.ok(docs.includes(`\`${second.slug}\` 99.3 (current)`))
  const labels = render('model-version').trim().split('\n')
  for (const { slug } of first.versions) {
    const matches = labels.filter((line) => line.startsWith(`model-version:${slug}|`))
    assert.equal(matches.length, 1, slug)
    assert.doesNotMatch(matches[0], /current|superseded|retired/i)
  }
}
console.log('PASS: finder kinds, CLI identifiers, version status and optional efforts')
NODE

# Decode PR review comments with the vendored normalizer, so the finder profiles
# harmon-init ships are tested against their real reader. A generated repository
# owns its profiles, so what they decode is not this test's to decide.
if [ -f template/agent-registry.json.jinja ]; then
    normalizer=".claude/skills/review/assets/normalize-finder-findings.mjs"
    node --input-type=module - "$registry" "$normalizer" <<'NODE' || fail "a PR finder profile does not decode its provider's comments"
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { readFileSync } from 'node:fs'

const [registry, normalizer] = process.argv.slice(2)
const { finders } = JSON.parse(readFileSync(registry, 'utf8'))
const head = 'a'.repeat(40)

// Returns the priorities of the decoded findings, or null when the normalizer
// finds no evidence for this head.
function decode(finder, lines, reviewed = head) {
  const body = [...lines, `**Reviewed commit:** \`${reviewed}\``].join('\n\n')
  const payload = {
    top_level_comments: [{ id: 1, user: { id: Number(finder.trusted_actor_id) }, body }]
  }
  const result = spawnSync(
    process.execPath,
    [
      normalizer, '--finder', finder.slug, '--stage', 'integration', '--round', '1',
      '--reviewed-head', head, '--registry', registry
    ],
    { input: JSON.stringify(payload), encoding: 'utf8' }
  )
  if (result.status === 3) return null
  assert.equal(result.status, 0, result.stderr)
  return JSON.parse(result.stdout).severity_hypotheses.map(({ priority }) => priority)
}

const badges = {
  'codex-cloud': (p) =>
    `**<sub><sub>![${p} Badge](https://img.shields.io/badge/${p}-x?style=flat)</sub></sub>  Title**`,
  claude: (p) => `**${p}: title** (\`a.sh:1\`)`
}
for (const [slug, badge] of Object.entries(badges)) {
  const finder = finders.find((entry) => entry.slug === slug)
  assert.ok(finder, `this registry has no ${slug} finder`)
  for (const priority of ['P0', 'P1', 'P2', 'P3']) {
    assert.deepEqual(decode(finder, [badge(priority)]), [priority], `${slug} badge ${priority}`)
  }
  // A plain mention of P3 keeps an unbadged finding at the P2 floor.
  assert.deepEqual(decode(finder, ['This drops the P3 rows.']), ['P2'], `${slug}: P3 mention`)
  assert.deepEqual(decode(finder, ['This skips the P0/P1 gate.']), ['P0'], `${slug}: P0/P1 mention`)
  if (slug === 'codex-cloud') {
    for (const priority of ['P1', 'P2']) {
      const mention = [`This drops the ${priority} rows.`]
      assert.deepEqual(decode(finder, mention), [priority], `${slug}: ${priority} mention`)
    }
    // One comment stays one finding, at the highest priority it is badged with.
    for (const [lines, expected] of [
      [[badge('P1'), badge('P0')], ['P0']],
      [[badge('P2'), 'This skips the P0/P1 gate.'], ['P2']],
      [[badge('P2'), `  ${badge('P1')}`], ['P1']],
      [[badge('P2'), `- ${badge('P1')}`], ['P1']],
      [[badge('P2'), 'P100 requests will be skipped.'], ['P2']],
      [[badge('P1'), '`![P3 Badge]` is only quoted here.'], ['P1']]
    ]) {
      assert.deepEqual(decode(finder, lines), expected, `${slug}: ${lines[1]}`)
    }
  }
  console.log(`PASS: ${slug} severity rules match the provider's badges`)
}

const claude = finders.find((entry) => entry.slug === 'claude')
const clean = ["Claude Review: Didn't find any major issues.", 'Claude Review complete.']
assert.deepEqual(decode(claude, clean), [], 'clean Claude review')
assert.equal(decode(claude, clean, 'b'.repeat(40)), null, 'clean Claude review of another head')
assert.equal(decode(claude, [...clean, 'Something else.']), null, 'unrecognized extra text')
console.log('PASS: a clean current-head Claude review has no findings')
NODE
else
    echo "SKIP: this generated repository owns its finder profiles; harmon-init tests the ones it ships"
fi

rejects() {
    local description="$1"
    local mutation="$2"
    local expected="$3"
    local output

    node --input-type=module - "$registry" "$mutated" "$mutation" <<'NODE' || {
import { readFile, writeFile } from 'node:fs/promises'

const [inputPath, outputPath, mutation] = process.argv.slice(2)
const registry = JSON.parse(await readFile(inputPath, 'utf8'))
const adapter = (slug) => registry.foreman_adapters.find((entry) => entry.slug === slug)
const family = (slug) => registry.families.find((entry) => entry.slug === slug)
const harness = (slug) => registry.harnesses.find((entry) => entry.slug === slug)
const role = (slug) => registry.roles.find((entry) => entry.slug === slug)
const finder = (slug) => registry.finders.find((entry) => entry.slug === slug)
const modelOf = (familySlug, modelSlug) => family(familySlug).models.find((m) => m.slug === modelSlug)

switch (mutation) {
  case 'duplicate-family':
    registry.families.push(structuredClone(registry.families[0]))
    break
  case 'duplicate-harness':
    registry.harnesses.push(structuredClone(registry.harnesses[0]))
    break
  case 'duplicate-legacy-claim-label':
    family('gpt').legacy_claim_labels = ['agent:claude-code']
    break
  case 'overlong-legacy-claim-label':
    family('gpt').legacy_claim_labels = [`agent:${'a'.repeat(45)}`]
    break
  case 'missing-model-owner':
    delete registry.harnesses[0].model_resolution.owner
    break
  case 'unknown-fixed-family':
    registry.harnesses[0].family_constraint.family = 'unknown'
    break
  case 'family-on-broker':
    for (const entry of registry.harnesses) {
      if (entry.family_constraint.kind === 'broker') entry.family_constraint.family = 'claude'
    }
    break
  case 'unknown-default-family':
    for (const entry of registry.harnesses) {
      if (entry.family_constraint.kind === 'broker') {
        entry.family_constraint.default_family = 'unknown'
        break
      }
    }
    break
  case 'default-family-on-fixed':
    registry.harnesses[0].family_constraint.default_family = 'claude'
    break
  case 'bad-local-suffix':
    harness('claude-code-minimax').slug = 'claude-code-minimax-local-extra'
    break
  case 'production-without-harness':
    adapter('claude').harness = null
    break
  case 'harness-axis':
    registry.labels.claim.axis = 'harness'
    break
  case 'retired-suggest-namespace':
    registry.labels.suggest = { ...registry.labels.claim, prefix: 'suggest' }
    break
  case 'retired-suggest-prefix':
    registry.labels.claim.prefix = 'suggest'
    break
  case 'public-mock':
    adapter('mock').provision_label = true
    break
  case 'bad-minimax-slug':
    harness('claude-code-minimax').slug = 'claude-code-mini'
    break
  case 'bad-claude-harness':
    adapter('claude').harness = 'qwen-code'
    break
  case 'non-production-claude':
    Object.assign(adapter('claude'), {
      classification: 'test-only',
      production_dispatchable: false,
      provision_label: false
    })
    break
  case 'overlong-display-name':
    // 65 chars: one over the family bound (64, from the longest description
    // wrapper) — the schema's maxLength must reject it declaratively (#680).
    registry.families[0].display_name = 'X'.repeat(65)
    break
  case 'overlong-adapter-display-name':
    // 48 chars: inside the shared 50 cap but over the adapter-specific 47 —
    // the foreman description wrapper is the longest, so the adapter bound is
    // tighter and needs its own declarative limit.
    adapter('claude').display_name = 'X'.repeat(48)
    break
  // ── roles[] (#635) ─────────────────────────────────────────────────────
  case 'missing-required-role':
    registry.roles = registry.roles.filter((entry) => entry.slug !== 'challenger')
    break
  case 'duplicate-role-slug':
    registry.roles.push(structuredClone(role('reviewer')))
    break
  case 'orchestrator-with-result-schema':
    role('orchestrator').result_schema = 'ai/schemas/result.implementer.schema.json'
    break
  case 'role-missing-result-schema':
    role('implementer').result_schema = null
    break
  case 'role-result-schema-unknown-value':
    role('integrator').result_schema = 'ai/schemas/result.nonexistent.schema.json'
    break
  case 'role-result-schema-wrong-role':
    // A schema-legal value (it is one of the four enum members) that names a
    // DIFFERENT role's own schema — challenge-review#635's own finding: this
    // used to pass because the check only asked "non-null and exists",
    // never "matches this role's own slug".
    role('challenger').result_schema = 'ai/schemas/result.reviewer.schema.json'
    break
  case 'challenger-with-writes':
    // A schema-legal value (borrowed from another role's own enum member) —
    // isolates the "challenger must be empty" semantic rule from the
    // separate closed-vocabulary enum check an arbitrary string would hit
    // instead.
    role('challenger').writes = ['gh pr ready']
    break
  case 'role-empty-writes':
    role('implementer').writes = []
    break
  case 'role-writes-wrong-content':
    // Schema-legal (every value is in the shared enum) but not THIS role's
    // own expected set — challenge round 3's own finding: non-emptiness
    // alone let a role borrow another role's write, or narrow its own.
    role('orchestrator').writes = ['gh pr ready']
    break
  case 'role-writes-borrowed-from-another-role':
    role('integrator').writes = ['the PR body', 'gh pr ready']
    break
  case 'role-writes-arbitrary-string':
    // Codex round 3's own example: an arbitrary string outside the shared
    // enum entirely (not merely another role's legitimate write).
    role('integrator').writes = ['merge main']
    break
  // ── finders[] (#635) ───────────────────────────────────────────────────
  case 'duplicate-finder-slug':
    registry.finders.push(structuredClone(finder('codex-adversarial')))
    break
  case 'pr-cloud-finder-on-pre-pr-stage':
    finder('codex-cloud').stages = ['challenge', 'integration']
    break
  case 'pr-cloud-finder-with-invocation':
    finder('codex-cloud').invocation = { type: 'taskfile-target', target: 'bogus' }
    break
  case 'local-cli-finder-with-collection':
    finder('codex-adversarial').collection = structuredClone(finder('codex-cloud').collection)
    break
  case 'local-cli-finder-with-trusted-actor':
    finder('codex-adversarial').trusted_actor_id = '1'
    finder('codex-adversarial').trusted_actor_login = 'someone'
    break
  case 'finder-mismatched-trusted-actor-pair':
    finder('codex-cloud').trusted_actor_login = null
    break
  case 'finder-non-numeric-trusted-actor-id':
    finder('codex-cloud').trusted_actor_id = 'chatgpt-codex-connector'
    break
  case 'finder-role-result-schema-mismatch':
    finder('codex-adversarial').result_schema = 'ai/schemas/result.reviewer.schema.json'
    break
  case 'finder-role-stage-affinity-violation':
    finder('codex-adversarial').stages = ['review']
    break
  case 'finder-null-role-with-result-schema':
    // review round 1's own finding: role:null skips the role-bound
    // result_schema check entirely, so a role-less finder could still
    // claim a real schema — an internally contradictory pair nothing
    // caught before the converse check was added.
    finder('codex-cloud').result_schema = 'ai/schemas/result.integrator.schema.json'
    break
  case 'finder-null-role-with-result-schema':
    // review round 1's own finding: role:null skipped this branch entirely,
    // so a role-less finder could still name a real result_schema.
    finder('codex-cloud').result_schema = 'ai/schemas/result.integrator.schema.json'
    break
  // ── trusted_orchestrator_actor_ids (#741) ─────────────────────────────
  case 'allowlist-missing':
    // Schema-legal by design (a consumer registry predating the field still
    // validates); consumers fail closed at the revision in effect instead.
    // Exercised through accepts(), not rejects().
    delete registry.trusted_orchestrator_actor_ids
    break
  case 'allowlist-empty':
    registry.trusted_orchestrator_actor_ids = []
    break
  case 'allowlist-string-id':
    // The finder field is a digits-only STRING; this one is integers only —
    // a digits-only string here is the plausible copy-paste mistake and
    // must be rejected structurally, never coerced.
    registry.trusted_orchestrator_actor_ids = ['37220977']
    break
  case 'allowlist-float-id':
    registry.trusted_orchestrator_actor_ids = [37220977.5]
    break
  case 'allowlist-duplicate-id':
    registry.trusted_orchestrator_actor_ids = [37220977, 37220977]
    break
  case 'allowlist-zero-id':
    registry.trusted_orchestrator_actor_ids = [0]
    break
  case 'allowlist-negative-id':
    registry.trusted_orchestrator_actor_ids = [-1]
    break
  case 'allowlist-finder-identity':
    // codex-cloud's own bot id — a finder identity vouches for findings,
    // never for a run record; the two allowlists must stay distinct.
    registry.trusted_orchestrator_actor_ids = [Number(finder('codex-cloud').trusted_actor_id)]
    break
  case 'allowlist-not-an-array':
    registry.trusted_orchestrator_actor_ids = 37220977
    break
  // ── model tier defaults (#635) ─────────────────────────────────────────
  case 'tier-rung-no-default':
    delete modelOf('qwen', 'plus').default
    break
  case 'tier-rung-multi-default':
    modelOf('qwen', 'coder-next').default = true
    break
  // ── model lines and versions (#1516) ──────────────────────────────────
  case 'line-missing-versions':
    delete modelOf('claude', 'opus').versions
    break
  case 'line-slug-embeds-version':
    modelOf('claude', 'opus').slug = 'opus-5'
    break
  case 'line-slug-embeds-prefixed-version':
    modelOf('deepseek', 'pro').slug = 'v4-pro'
    break
  case 'version-slug-bad-shape':
    modelOf('claude', 'opus').versions[0].slug = '5_5'
    break
  case 'duplicate-version-slug':
    modelOf('gemini', 'flash').versions[2].slug = '3.7'
    break
  case 'no-current-version':
    Object.assign(modelOf('claude', 'opus').versions[0], { status: 'retired', retired: true })
    break
  case 'current-version-not-first':
    modelOf('gemini', 'flash').versions.reverse()
    break
  case 'versions-not-newest-first': {
    // 3.8, 3.6, 3.7 — current first, but the retired tail is out of order.
    const versions = modelOf('gemini', 'flash').versions
    versions.splice(1, 2, versions[2], versions[1])
    break
  }
  case 'current-version-tier-override':
    modelOf('claude', 'opus').versions[0].tier = 'apex'
    break
  // ── reasoning efforts (#1516) ──────────────────────────────────────────
  case 'effort-ladder-missing':
    delete registry.effort_ladder
    break
  case 'effort-ladder-out-of-order':
    registry.effort_ladder = ['low', 'minimal', 'medium', 'high', 'xhigh', 'max']
    break
  case 'effort-ladder-unknown-level':
    registry.effort_ladder.push('turbo')
    break
  case 'harness-missing-efforts':
    delete harness('codex-cli').efforts
    break
  case 'harness-effort-off-ladder':
    registry.effort_ladder = registry.effort_ladder.filter((effort) => effort !== 'max')
    break
  case 'harness-ultra-off-ladder':
    registry.effort_ladder = registry.effort_ladder.filter((effort) => effort !== 'ultra')
    break
  case 'effort-ladder-ultra-out-of-order':
    registry.effort_ladder = ['minimal', 'low', 'medium', 'high', 'xhigh', 'ultra', 'max']
    break
  case 'harness-efforts-out-of-order':
    harness('codex-cli').efforts.reverse()
    break
  case 'harness-duplicate-effort':
    harness('codex-cli').efforts.push('high')
    break
  // ── harness write-restriction (#635) ────────────────────────────────────
  case 'harness-write-restricted-without-capability':
    harness('codex-cli').can_restrict_writes = false
    break
  default:
    throw new Error(`unknown mutation: ${mutation}`)
}

await writeFile(outputPath, `${JSON.stringify(registry, null, 2)}\n`)
NODE
        fail "could not build mutation: $description"
        return
    }
    if output="$(node "$validator" "$mutated" "$schema" 2>&1)"; then
        fail "validator accepted mutation: $description"
    fi
    case "$output" in
    *"$expected"*) ;;
    *) fail "$description failed for the wrong reason: $output" ;;
    esac
    echo "PASS: rejects $description"
}

accepts() {
    local description="$1"
    local mutation="$2"
    local output

    node --input-type=module - "$registry" "$mutated" "$mutation" <<'NODE' || {
import { readFile, writeFile } from 'node:fs/promises'

const [inputPath, outputPath, mutation] = process.argv.slice(2)
const registry = JSON.parse(await readFile(inputPath, 'utf8'))
const harness = (slug) => registry.harnesses.find((entry) => entry.slug === slug)

switch (mutation) {
  case 'allowlist-missing':
    delete registry.trusted_orchestrator_actor_ids
    break
  case 'versions-newest-first': {
    // 3.8, 3.7, 3.6 — stated explicitly so the case does not lean on the data.
    const flash = registry.families
      .find((entry) => entry.slug === 'gemini')
      .models.find((entry) => entry.slug === 'flash')
    const bySlug = new Map(flash.versions.map((version) => [version.slug, version]))
    flash.versions = ['3.8', '3.7', '3.6'].map((slug) => bySlug.get(slug))
    break
  }
  case 'versions-numeric-order': {
    // 3.10 is newer than 3.9: components compare as numbers, not strings.
    const opus = registry.families
      .find((entry) => entry.slug === 'claude')
      .models.find((entry) => entry.slug === 'opus')
    opus.versions = [
      { slug: '3.10', display_name: 'Opus 3.10', status: 'current' },
      { slug: '3.9', display_name: 'Opus 3.9', status: 'retired', retired: true }
    ]
    break
  }
  case 'two-current-versions': {
    // A line may keep more than one version current (#2222): both stay
    // recordable and usable. Stated explicitly so the case does not lean on
    // the data.
    const opus = registry.families
      .find((entry) => entry.slug === 'claude')
      .models.find((entry) => entry.slug === 'opus')
    opus.versions = [
      { slug: '5.6', display_name: 'Opus 5.6', status: 'current' },
      { slug: '5.5', display_name: 'Opus 5.5', status: 'current' },
      { slug: '5.4', display_name: 'Opus 5.4', status: 'retired', retired: true }
    ]
    break
  }
  case 'codex-minimal-on-ladder':
    harness('codex-cli').efforts.unshift('minimal')
    break
  case 'effort-ladder-subset':
    registry.effort_ladder = registry.effort_ladder.filter((effort) => effort !== 'minimal')
    for (const entry of registry.harnesses) {
      entry.efforts = entry.efforts.filter((effort) => effort !== 'minimal')
    }
    for (const family of registry.families) {
      for (const model of family.models) {
        for (const version of model.versions) {
          if (version.efforts) {
            version.efforts = version.efforts.filter((effort) => effort !== 'minimal')
          }
          if (version.default_effort === 'minimal') {
            delete version.default_effort
          }
        }
      }
    }
    break
  default:
    throw new Error(`unknown accepted mutation: ${mutation}`)
}

await writeFile(outputPath, `${JSON.stringify(registry, null, 2)}\n`)
NODE
        fail "could not build accepted mutation: $description"
        return
    }
    if ! output="$(node "$validator" "$mutated" "$schema" 2>&1)"; then
        fail "validator rejected $description: $output"
    fi
    echo "PASS: accepts $description"
}

build_schema_case() {
    local mutation="$1"

    node --input-type=module - \
        "$registry" "$schema" "$mutated" "$mutated_schema" "$mutation" <<'NODE'
import { readFile, writeFile } from 'node:fs/promises'

const [registryInput, schemaInput, registryOutput, schemaOutput, mutation] =
  process.argv.slice(2)
const registry = JSON.parse(await readFile(registryInput, 'utf8'))
const schema = JSON.parse(await readFile(schemaInput, 'utf8'))
const instanceObject = { alpha: 1, beta: 2 }
const reorderedObject = { beta: 2, alpha: 1 }

switch (mutation) {
  case 'legacy-finder-kind': {
    const finder = registry.finders.find((entry) => entry.kind === 'cli')
    finder.slug = 'legacy-check'
    delete finder.kind
    schema.$defs.finder.required = schema.$defs.finder.required.filter((key) => key !== 'kind')
    break
  }
  case 'reordered-const':
    registry.schema_version = instanceObject
    schema.properties.schema_version = { const: reorderedObject }
    break
  case 'reordered-enum':
    registry.schema_version = instanceObject
    schema.properties.schema_version = { enum: [reorderedObject] }
    break
  case 'reordered-enum-duplicates':
    schema.properties.schema_version = { enum: [instanceObject, reorderedObject] }
    break
  case 'reordered-unique-items':
    registry.schema_version = [instanceObject, reorderedObject]
    schema.properties.schema_version = { type: 'array', uniqueItems: true }
    break
  case 'distinct-unique-items':
    registry.schema_version = [{ value: 1 }, { value: '1' }]
    schema.properties.schema_version = { type: 'array', uniqueItems: true }
    break
  case 'unicode-min-length':
    registry.schema_version = '😀'
    schema.properties.schema_version = { type: 'string', minLength: 2 }
    break
  case 'unicode-min-length-exact':
    registry.schema_version = '😀x'
    schema.properties.schema_version = { type: 'string', minLength: 2 }
    break
  default:
    throw new Error(`unknown schema mutation: ${mutation}`)
}

await writeFile(registryOutput, `${JSON.stringify(registry, null, 2)}\n`)
await writeFile(schemaOutput, `${JSON.stringify(schema, null, 2)}\n`)
NODE
}

accepts_schema_case() {
    local description="$1"
    local mutation="$2"
    local output

    build_schema_case "$mutation"
    if ! output="$(node "$validator" "$mutated" "$mutated_schema" 2>&1)"; then
        fail "validator rejected $description: $output"
    fi
    echo "PASS: accepts $description"
}

rejects_schema_case() {
    local description="$1"
    local mutation="$2"
    local expected="$3"
    local output

    build_schema_case "$mutation"
    if output="$(node "$validator" "$mutated" "$mutated_schema" 2>&1)"; then
        fail "validator accepted $description"
    fi
    case "$output" in
    *"$expected"*) ;;
    *) fail "$description failed for the wrong reason: $output" ;;
    esac
    echo "PASS: rejects $description"
}

rejects "duplicate family slugs" \
    'duplicate-family' \
    'duplicate family slug'
rejects "duplicate harness slugs" \
    'duplicate-harness' \
    'duplicate harness slug'
rejects "legacy claim labels shared by two families" \
    'duplicate-legacy-claim-label' \
    'legacy claim label agent:claude-code is shared by families claude and gpt'
rejects "legacy claim labels over GitHub's limit" \
    'overlong-legacy-claim-label' \
    'must contain at most 50 character(s)'
rejects "missing model-resolution ownership" \
    'missing-model-owner' \
    'missing required property owner'
rejects "unknown fixed-family constraints" \
    'unknown-fixed-family' \
    'references unknown family unknown'
rejects "family values on broker harnesses" \
    'family-on-broker' \
    'did you mean default_family'
rejects "a broker default_family referencing an unknown family" \
    'unknown-default-family' \
    'default_family references unknown family unknown'
rejects "a default_family on a fixed constraint" \
    'default-family-on-fixed' \
    'default_family on a fixed constraint'
rejects "a provider-rewired harness slug with an unsanctioned suffix" \
    'bad-local-suffix' \
    'must be named claude-code-<fixed-family> or claude-code-<fixed-family>-local'
rejects "production adapters without a harness mapping" \
    'production-without-harness' \
    'needs a production harness mapping'
rejects "harness-centric claim labels" \
    'harness-axis' \
    'must equal "model"'
rejects "the retired suggest namespace" \
    'retired-suggest-namespace' \
    'unexpected property suggest'
rejects "the retired suggest prefix in the claim contract" \
    'retired-suggest-prefix' \
    'must be one of'
rejects "public labels for the test-only mock adapter" \
    'public-mock' \
    'test-only Foreman adapter mock cannot dispatch or provision a public label'
rejects "a non-normalized MiniMax harness slug" \
    'bad-minimax-slug' \
    'must be named claude-code-<fixed-family>'
rejects "a legacy claude adapter mapped to the wrong harness" \
    'bad-claude-harness' \
    'legacy Foreman adapter claude must map claude.sh to harness claude-code'
rejects "a non-production legacy claude adapter" \
    'non-production-claude' \
    'legacy Foreman adapter claude must be production-dispatchable and provisionable'
rejects "a display_name over the schema's declarative length cap" \
    'overlong-display-name' \
    'must contain at most 64 character(s)'
rejects "an adapter display_name over its tighter 47-char cap" \
    'overlong-adapter-display-name' \
    'must contain at most 47 character(s)'
rejects "roles[] missing a required role slug" \
    'missing-required-role' \
    'roles[] is missing required role challenger'
rejects "duplicate role slugs" \
    'duplicate-role-slug' \
    'duplicate role slug'
rejects "orchestrator declaring a result_schema" \
    'orchestrator-with-result-schema' \
    'role orchestrator returns no result and must have result_schema: null'
rejects "a non-orchestrator role with no result_schema" \
    'role-missing-result-schema' \
    'role implementer must name its own result schema'
rejects "a role naming a result_schema value outside the closed enum" \
    'role-result-schema-unknown-value' \
    'must be one of'
rejects "a role naming a different role's own result_schema" \
    'role-result-schema-wrong-role' \
    'must name its own result schema'
rejects "challenger declaring external writes" \
    'challenger-with-writes' \
    'role challenger must declare no external writes'
rejects "a non-write-restricted role with empty writes" \
    'role-empty-writes' \
    'role implementer must declare its permitted external writes'
rejects "a role's writes narrowed to a subset of its own expected set" \
    'role-writes-wrong-content' \
    'writes must exactly match its own expected set'
rejects "a role's writes containing another role's own write" \
    'role-writes-borrowed-from-another-role' \
    'writes must exactly match its own expected set'
rejects "a role's writes containing a string outside the shared vocabulary entirely" \
    'role-writes-arbitrary-string' \
    'must be one of'
rejects "duplicate finder slugs" \
    'duplicate-finder-slug' \
    'duplicate finder slug'
rejects "a pr-cloud finder configured for a pre-PR stage" \
    'pr-cloud-finder-on-pre-pr-stage' \
    'cannot serve a stage that runs before a PR exists'
rejects "a pr-cloud finder declaring an invocation" \
    'pr-cloud-finder-with-invocation' \
    'pr-cloud finders are collected, never invoked'
rejects "a local-cli finder declaring a collection protocol" \
    'local-cli-finder-with-collection' \
    'local-cli finders are invoked, never collected'
rejects "a local-cli finder declaring a trusted_actor_id" \
    'local-cli-finder-with-trusted-actor' \
    'trusted_actor_id and trusted_actor_login must both be null'
rejects "a finder with trusted_actor_id/login split (one null, one not)" \
    'finder-mismatched-trusted-actor-pair' \
    'must set trusted_actor_id and trusted_actor_login together'
rejects "a finder trusted_actor_id that is not digits-only" \
    'finder-non-numeric-trusted-actor-id' \
    'must be a digits-only GitHub actor id'
rejects "a finder whose result_schema disagrees with its declared role" \
    'finder-role-result-schema-mismatch' \
    "does not match that role's own result_schema"
rejects "a finder configured outside its declared role's stage affinity" \
    'finder-role-stage-affinity-violation' \
    "outside that role's own affinity"
rejects "a role-less finder that still names a real result_schema" \
    'finder-null-role-with-result-schema' \
    'a role-less finder has no role to derive an expected schema from'
rejects "a role-less finder naming a real result_schema" \
    'finder-null-role-with-result-schema' \
    'has no role to derive an expected schema from'
rejects "a multi-model family-tier rung with no default" \
    'tier-rung-no-default' \
    'and none is marked default'
rejects "a multi-model family-tier rung with two defaults" \
    'tier-rung-multi-default' \
    'at most one may be default'
rejects "a model line without a versions list" \
    'line-missing-versions' \
    'missing required property versions'
rejects "a line slug with a bare version segment" \
    'line-slug-embeds-version' \
    'embeds a version in its slug (segment 5)'
rejects "a line slug with a prefixed version segment" \
    'line-slug-embeds-prefixed-version' \
    'embeds a version in its slug (segment v4)'
rejects "a version slug outside the dotted-segment shape" \
    'version-slug-bad-shape' \
    'must be lowercase alphanumeric segments separated by . or -'
rejects "duplicate version slugs within one line" \
    'duplicate-version-slug' \
    'has duplicate version slug: 3.7'
rejects "a line with no current version" \
    'no-current-version' \
    'has 0 current versions'
rejects "a current version listed after a retired one" \
    'current-version-not-first' \
    'a current one leads'
rejects "versions that are not newest first (3.8, 3.6, 3.7)" \
    'versions-not-newest-first' \
    'lists version 3.7 after 3.6 — versions must be newest first'
rejects "a tier override on a current version" \
    'current-version-tier-override' \
    'only a retired version may carry its own tier'
rejects "a registry with no effort_ladder" \
    'effort-ladder-missing' \
    'missing required property effort_ladder'
rejects "an effort_ladder out of canonical order" \
    'effort-ladder-out-of-order' \
    'effort_ladder ["low","minimal","medium","high","xhigh","max"] is out of order'
rejects "an effort_ladder level outside the closed vocabulary" \
    'effort-ladder-unknown-level' \
    'must be one of'
rejects "a harness with no efforts list" \
    'harness-missing-efforts' \
    'missing required property efforts'
rejects "a harness effort that is not on the ladder" \
    'harness-effort-off-ladder' \
    'harness claude-code declares effort(s) max that are not on effort_ladder'
rejects "codex-cli ultra missing from the ladder" \
    'harness-ultra-off-ladder' \
    'harness codex-cli declares effort(s) ultra that are not on effort_ladder'
rejects "ultra before max on the ladder" \
    'effort-ladder-ultra-out-of-order' \
    'effort_ladder ["minimal","low","medium","high","xhigh","ultra","max"] is out of order'
rejects "harness efforts out of ladder order" \
    'harness-efforts-out-of-order' \
    'harness codex-cli efforts ["ultra","max","xhigh","high","medium","low"] are out of ladder order'
rejects "a repeated harness effort" \
    'harness-duplicate-effort' \
    'items must be unique'
rejects "a write-restricted role on a harness that cannot restrict writes" \
    'harness-write-restricted-without-capability' \
    'must not dispatch a write-restricted role'

# ── trusted_orchestrator_actor_ids (#741) ───────────────────────────────────
# The registry's own copy must carry the maintainer's live actor id (looked
# up, never guessed), and it must be exactly the shape consumers read: JSON
# integers. A consumer's jq reader compares against a number, so a
# digits-only string here would silently authenticate nobody.
if [ -f template/agent-registry.schema.json ] && [ "$registry" = "agent-registry.json" ]; then
    node --input-type=module - "$registry" <<'NODE'
import { readFile } from 'node:fs/promises'

const registry = JSON.parse(await readFile(process.argv[2], 'utf8'))
const ids = registry.trusted_orchestrator_actor_ids
if (!Array.isArray(ids) || ids.length === 0) {
  throw new Error('harmon-init root registry must populate trusted_orchestrator_actor_ids')
}
if (!ids.every((id) => Number.isInteger(id) && id >= 1)) {
  throw new Error(`trusted_orchestrator_actor_ids must be positive integers: ${JSON.stringify(ids)}`)
}
NODE
    echo "PASS: harmon-init root registry populates trusted_orchestrator_actor_ids with integer ids"
fi

# ── Root vs template/agent-registry.json.jinja parity (#2047) ───────────────
# Keep canonical agent-registry.json and template/agent-registry.json.jinja
# aligned on Gemini model lines/versions/tiers and Antigravity's effort ladder.
if [ -f template/agent-registry.json.jinja ] && [ "$registry" = "agent-registry.json" ]; then
    node --input-type=module - "$registry" "template/agent-registry.json.jinja" <<'NODE'
import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'

const [rootPath, templatePath] = process.argv.slice(2)
const root = JSON.parse(await readFile(rootPath, 'utf8'))
const templateText = await readFile(templatePath, 'utf8')

// Extract a top-level JSON array property from the Jinja twin without
// evaluating unrelated Jinja conditionals in other keys (finders, allowlist).
function extractTopLevelArray(source, key) {
  const match = new RegExp(`^  "${key}":\\s*\\[`, 'm').exec(source)
  if (!match) {
    throw new Error(`${templatePath} is missing top-level "${key}" array`)
  }
  const start = match.index + match[0].length - 1
  let depth = 0
  let inString = false
  let escaped = false
  for (let index = start; index < source.length; index += 1) {
    const ch = source[index]
    if (inString) {
      if (escaped) {
        escaped = false
      } else if (ch === '\\') {
        escaped = true
      } else if (ch === '"') {
        inString = false
      }
      continue
    }
    if (ch === '"') {
      inString = true
    } else if (ch === '[' || ch === '{') {
      depth += 1
    } else if (ch === ']' || ch === '}') {
      depth -= 1
      if (depth === 0) {
        return JSON.parse(source.slice(start, index + 1))
      }
    }
  }
  throw new Error(`${templatePath} "${key}" array has unterminated brackets`)
}

function assertGeminiAndAntigravityParity(canonicalRegistry, twinFamilies, twinHarnesses) {
  const rootGemini = canonicalRegistry.families.find((family) => family.slug === 'gemini')
  const twinGemini = twinFamilies.find((family) => family.slug === 'gemini')
  assert.ok(rootGemini, 'canonical registry missing gemini family')
  assert.ok(twinGemini, 'template registry missing gemini family')
  assert.deepStrictEqual(
    twinGemini.models,
    rootGemini.models,
    'template/agent-registry.json.jinja gemini models disagree with agent-registry.json'
  )

  const rootAntigravity = canonicalRegistry.harnesses.find(
    (harness) => harness.slug === 'antigravity'
  )
  const twinAntigravity = twinHarnesses.find((harness) => harness.slug === 'antigravity')
  assert.ok(rootAntigravity, 'canonical registry missing antigravity harness')
  assert.ok(twinAntigravity, 'template registry missing antigravity harness')
  assert.deepStrictEqual(
    twinAntigravity.efforts,
    rootAntigravity.efforts,
    'template/agent-registry.json.jinja antigravity efforts disagree with agent-registry.json'
  )
}

const templateFamilies = extractTopLevelArray(templateText, 'families')
const templateHarnesses = extractTopLevelArray(templateText, 'harnesses')

// Both source inventories must satisfy the pinned reader before rendering.
for (const families of [root.families, templateFamilies]) {
  for (const family of families) {
    for (const model of family.models) {
      for (const version of model.versions) {
        if (version.status === 'retired') {
          assert.equal(version.retired, true, `missing retired mirror on ${family.slug}/${model.slug} ${version.slug}`)
        }
      }
    }
  }
}

assertGeminiAndAntigravityParity(root, templateFamilies, templateHarnesses)
console.log(
  'PASS: agent-registry.json and template/agent-registry.json.jinja agree on gemini models and antigravity efforts'
)

const skewedGeminiFamilies = structuredClone(templateFamilies)
skewedGeminiFamilies.find((family) => family.slug === 'gemini').models.pop()
assert.throws(
  () => assertGeminiAndAntigravityParity(root, skewedGeminiFamilies, templateHarnesses),
  /gemini models disagree/
)
console.log('PASS: twin parity check fails when gemini models disagree')

const skewedAntigravityHarnesses = structuredClone(templateHarnesses)
skewedAntigravityHarnesses.find((harness) => harness.slug === 'antigravity').efforts = []
assert.throws(
  () => assertGeminiAndAntigravityParity(root, templateFamilies, skewedAntigravityHarnesses),
  /antigravity efforts disagree/
)
console.log('PASS: twin parity check fails when antigravity efforts disagree')
NODE
fi
accepts "a registry with no trusted_orchestrator_actor_ids at all (schema-legal; consumers fail closed at the revision in effect)" \
    'allowlist-missing'
accepts "versions listed newest first (3.8, 3.7, 3.6)" \
    'versions-newest-first'
accepts "numeric version components compared as numbers (3.10 before 3.9)" \
    'versions-numeric-order'
accepts "two current versions on one line, newest first" \
    'two-current-versions'
accepts "codex-cli declaring minimal when it is on the ladder" \
    'codex-minimal-on-ladder'
accepts "an effort_ladder that omits a level but keeps canonical order" \
    'effort-ladder-subset'
rejects "an empty trusted_orchestrator_actor_ids allowlist" \
    'allowlist-empty' \
    'trusted_orchestrator_actor_ids: must contain at least 1 item(s)'
rejects "a digits-only STRING in trusted_orchestrator_actor_ids (integers only, never coerced)" \
    'allowlist-string-id' \
    'trusted_orchestrator_actor_ids[0]: expected integer, found string'
rejects "a non-integer number in trusted_orchestrator_actor_ids" \
    'allowlist-float-id' \
    'trusted_orchestrator_actor_ids[0]: expected integer, found number'
rejects "a duplicate id in trusted_orchestrator_actor_ids" \
    'allowlist-duplicate-id' \
    'trusted_orchestrator_actor_ids: items must be unique'
rejects "a zero id in trusted_orchestrator_actor_ids" \
    'allowlist-zero-id' \
    'must be a positive integer GitHub actor id'
rejects "a negative id in trusted_orchestrator_actor_ids" \
    'allowlist-negative-id' \
    'must be a positive integer GitHub actor id'
rejects "a finder's own trusted_actor_id listed as a trusted orchestrator" \
    'allowlist-finder-identity' \
    "is finder codex-cloud's own trusted_actor_id"
rejects "a scalar trusted_orchestrator_actor_ids (must be an array)" \
    'allowlist-not-an-array' \
    'trusted_orchestrator_actor_ids: expected array, found integer'

node --input-type=module - "$schema" "$mutated_schema" <<'NODE'
import { readFile, writeFile } from 'node:fs/promises'

const [inputPath, outputPath] = process.argv.slice(2)
const schema = JSON.parse(await readFile(inputPath, 'utf8'))
schema.minProperties = 99
await writeFile(outputPath, `${JSON.stringify(schema, null, 2)}\n`)
NODE
if output="$(node "$validator" "$registry" "$mutated_schema" 2>&1)"; then
    fail "validator accepted an unsupported schema keyword"
fi
case "$output" in
*'unsupported schema keyword minProperties'*) ;;
*) fail "unsupported schema keyword failed for the wrong reason: $output" ;;
esac
echo "PASS: rejects unsupported schema keywords"

node --input-type=module - "$schema" "$mutated_schema" <<'NODE'
import { readFile, writeFile } from 'node:fs/promises'

const [inputPath, outputPath] = process.argv.slice(2)
const schema = JSON.parse(await readFile(inputPath, 'utf8'))
schema.$defs.model.properties.display_name.minLength = 'one'
await writeFile(outputPath, `${JSON.stringify(schema, null, 2)}\n`)
NODE
if output="$(node "$validator" "$registry" "$mutated_schema" 2>&1)"; then
    fail "validator accepted a malformed minLength value"
fi
case "$output" in
*'minLength: must be a non-negative integer'*) ;;
*) fail "malformed minLength failed for the wrong reason: $output" ;;
esac
echo "PASS: rejects malformed supported schema keyword values"

node --input-type=module - "$schema" "$mutated_schema" <<'NODE'
import { readFile, writeFile } from 'node:fs/promises'

const [inputPath, outputPath] = process.argv.slice(2)
const schema = JSON.parse(await readFile(inputPath, 'utf8'))
schema.$defs.model.properties.display_name = {
  $ref: '#/properties/schema_version/const'
}
await writeFile(outputPath, `${JSON.stringify(schema, null, 2)}\n`)
NODE
if output="$(node "$validator" "$registry" "$mutated_schema" 2>&1)"; then
    fail "validator accepted a reference to a primitive schema node"
fi
case "$output" in
*'does not resolve to an object schema'*) ;;
*) fail "primitive schema reference failed for the wrong reason: $output" ;;
esac
echo "PASS: rejects references to primitive schema nodes"

node --input-type=module - "$schema" "$mutated_schema" <<'NODE'
import { readFile, writeFile } from 'node:fs/promises'

const [inputPath, outputPath] = process.argv.slice(2)
const schema = JSON.parse(await readFile(inputPath, 'utf8'))
schema.$defs.model.properties.display_name = {
  $ref: '#/__proto__'
}
await writeFile(outputPath, `${JSON.stringify(schema, null, 2)}\n`)
NODE
if output="$(node "$validator" "$registry" "$mutated_schema" 2>&1)"; then
    fail "validator accepted an inherited schema reference target"
fi
case "$output" in
*'does not resolve to an object schema'*) ;;
*) fail "inherited schema reference failed for the wrong reason: $output" ;;
esac
echo "PASS: rejects inherited properties while resolving references"

node --input-type=module - "$schema" "$mutated_schema" <<'NODE'
import { readFile, writeFile } from 'node:fs/promises'

const [inputPath, outputPath] = process.argv.slice(2)
const schema = JSON.parse(await readFile(inputPath, 'utf8'))
schema.$defs.model.properties.display_name = {
  $ref: '#/$defs/model/properties'
}
await writeFile(outputPath, `${JSON.stringify(schema, null, 2)}\n`)
NODE
if output="$(node "$validator" "$registry" "$mutated_schema" 2>&1)"; then
    fail "validator accepted a reference to a schema-container object"
fi
case "$output" in
*'unsupported schema keyword slug'*) ;;
*) fail "schema-container reference failed for the wrong reason: $output" ;;
esac
echo "PASS: audits resolved reference targets as schemas"

node --input-type=module - "$schema" "$mutated_schema" <<'NODE'
import { readFile, writeFile } from 'node:fs/promises'

const [inputPath, outputPath] = process.argv.slice(2)
const schema = JSON.parse(await readFile(inputPath, 'utf8'))
schema.$defs.cycle = { $ref: '#/$defs/cycle' }
await writeFile(outputPath, `${JSON.stringify(schema, null, 2)}\n`)
NODE
if output="$(node "$validator" "$registry" "$mutated_schema" 2>&1)"; then
    fail "validator accepted a cyclic schema reference"
fi
case "$output" in
*'cyclic schema references are not supported'*) ;;
*) fail "cyclic schema reference failed for the wrong reason: $output" ;;
esac
echo "PASS: rejects cyclic schema references without recursing forever"

node --input-type=module - "$schema" "$mutated_schema" <<'NODE'
import { readFile, writeFile } from 'node:fs/promises'

const [inputPath, outputPath] = process.argv.slice(2)
const schema = JSON.parse(await readFile(inputPath, 'utf8'))
schema.properties.schema_version = { type: 'number' }
await writeFile(outputPath, `${JSON.stringify(schema, null, 2)}\n`)
NODE
if ! output="$(node "$validator" "$registry" "$mutated_schema" 2>&1)"; then
    fail "validator rejected an integer instance under a number schema: $output"
fi
echo "PASS: accepts integer instances under number schemas"

rejects_schema_case \
    "a finder without kind even when the supplied schema allows it" \
    'legacy-finder-kind' \
    'finder legacy-check: set kind to cli for local-cli'
accepts_schema_case \
    "structurally equal const objects with reordered properties" \
    'reordered-const'
accepts_schema_case \
    "structurally equal enum objects with reordered properties" \
    'reordered-enum'
rejects_schema_case \
    "structurally duplicate enum objects with reordered properties" \
    'reordered-enum-duplicates' \
    'enum: must contain unique values'
rejects_schema_case \
    "structurally duplicate uniqueItems objects with reordered properties" \
    'reordered-unique-items' \
    'items must be unique'
accepts_schema_case \
    "structurally distinct uniqueItems values" \
    'distinct-unique-items'
rejects_schema_case \
    "one Unicode code point under minLength 2" \
    'unicode-min-length' \
    'must contain at least 2 character(s)'
accepts_schema_case \
    "two Unicode code points at minLength 2" \
    'unicode-min-length-exact'

node --input-type=module - "$schema" "$mutated_schema" <<'NODE'
import { readFile, writeFile } from 'node:fs/promises'

const [inputPath, outputPath] = process.argv.slice(2)
const schema = JSON.parse(await readFile(inputPath, 'utf8'))
schema.properties.families.items = false
await writeFile(outputPath, `${JSON.stringify(schema, null, 2)}\n`)
NODE
if output="$(node "$validator" "$registry" "$mutated_schema" 2>&1)"; then
    fail "validator accepted a boolean items schema"
fi
case "$output" in
*'boolean and non-object schemas are not supported'*) ;;
*) fail "boolean items schema failed for the wrong reason: $output" ;;
esac
echo "PASS: rejects boolean items schemas"

# ── Astra 6.3 is a recordable implementer version (#2222) ────────────────────
# Check membership directly. Newer skills can record unlisted versions and
# older skills lack --require-registered. Keep the runtime smoke test below
# for consumers that vendor the skill.
record_implementer=""
for candidate in .agents/skills/implement/assets/record-implementer.sh \
    .claude/skills/implement/assets/record-implementer.sh \
    ai/skills/universal/implement/assets/record-implementer.sh; do
    if [ -x "$candidate" ]; then
        record_implementer="$candidate"
        break
    fi
done
has_astra="$(node -e '
const r = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"))
const gpt = (r.families || []).find((f) => f.slug === "gpt")
const astra = gpt && (gpt.models || []).find((m) => m.slug === "astra")
const codex = (r.harnesses || []).find((h) => h.slug === "codex-cli")
if (astra && codex && !astra.versions.some((version) => version.slug === "6.3")) {
  console.error("TEST FAIL: gpt/astra 6.3 must be registered in " + process.argv[1])
  process.exit(1)
}
process.stdout.write(astra && codex ? "yes" : "no")
' "$registry")"
if [ -n "$record_implementer" ] && [ "$has_astra" = "yes" ]; then
    astra_out="$("$record_implementer" validate --registry "$registry" \
        --harness codex-cli --family gpt --model astra --version 6.3 --effort high)" ||
        fail "record-implementer refuses gpt/astra 6.3 against $registry"
    grep -Fqx 'model-version:6.3' <<<"$astra_out" ||
        fail "record-implementer did not emit model-version:6.3 for gpt/astra"
    echo "PASS: gpt/astra 6.3 is a recordable implementer version"
else
    echo "SKIP: implement skill is not vendored or the registry has no gpt/astra line"
fi

# --- Label provenance: tier:<role>:<tier> resolution (#635) ----------------
# specs/dev-flow-v2.md 'Labels resolve role names through the registry':
# resolveRoleTierLabel (scripts/lib/registry-roles.mjs) is imported directly
# rather than invoked as a CLI, so this exercises the exact function the
# orchestrator will later call, not a reimplementation of it.
node --input-type=module - "$registry" <<'NODE'
import { readFile } from 'node:fs/promises'
import { resolveRoleTierLabel, TIER_ORDER } from './scripts/lib/registry-roles.mjs'

const [registryPath] = process.argv.slice(2)
const registry = JSON.parse(await readFile(registryPath, 'utf8'))

let failures = 0
function expect(description, condition) {
  if (condition) {
    console.log(`PASS: ${description}`)
  } else {
    console.error(`FAIL: ${description}`)
    failures += 1
  }
}

const ok = resolveRoleTierLabel('tier:challenger:standard', registry)
expect('resolves a known role and tier', ok.ok === true && ok.role === 'challenger' && ok.tier === 'standard')

const unknownRole = resolveRoleTierLabel('tier:bogus:standard', registry)
expect(
  'rejects an unknown role',
  unknownRole.ok === false && unknownRole.error.includes('unknown role: bogus')
)

const unknownTier = resolveRoleTierLabel('tier:challenger:ultra', registry)
expect(
  'rejects an unknown tier',
  unknownTier.ok === false && unknownTier.error.includes('unknown tier: ultra')
)

const malformed = resolveRoleTierLabel('suggest:claude', registry)
expect('rejects a label that is not tier:<role>:<tier> shaped', malformed.ok === false)

expect(
  'TIER_ORDER excludes adaptive (a config resolution input, never a concrete tier)',
  !TIER_ORDER.includes('adaptive')
)

// The bottom-rung rename (ADR 2026-12-20): `local` is the deprecated alias of
// `micro`; a tier:<role>:local label resolves as the declared bottom rung,
// with a warning, and is never unknown.
expect('TIER_ORDER is the micro ladder', TIER_ORDER.join(',') === 'micro,economy,standard,frontier,apex')
const micro = resolveRoleTierLabel('tier:implementer:micro', registry)
expect('resolves tier:<role>:micro with no warning', micro.ok === true && micro.tier === 'micro' && micro.warning === undefined)
const alias = resolveRoleTierLabel('tier:implementer:local', registry)
expect(
  'resolves tier:<role>:local as micro with a warning naming the rename',
  alias.ok === true && alias.tier === 'micro' && /renamed from "local" to "micro"/.test(alias.warning ?? '')
)
const legacyLadder = ['local', 'economy', 'standard', 'frontier', 'apex']
const legacyMicro = resolveRoleTierLabel('tier:implementer:micro', registry, legacyLadder)
expect(
  'under a policy declaring local, tier:<role>:micro resolves as local with a warning',
  legacyMicro.ok === true && legacyMicro.tier === 'local' && typeof legacyMicro.warning === 'string'
)
const legacyLocal = resolveRoleTierLabel('tier:implementer:local', registry, legacyLadder)
expect('under a policy declaring local, tier:<role>:local resolves with no warning', legacyLocal.ok === true && legacyLocal.tier === 'local' && legacyLocal.warning === undefined)
const mixed = resolveRoleTierLabel('tier:implementer:micro', registry, ['micro', 'local', 'economy', 'standard', 'frontier', 'apex'])
expect('refuses a ladder naming both bottom spellings', mixed.ok === false && /not an accepted tier_order/.test(mixed.error))

for (const requiredRole of ['orchestrator', 'implementer', 'challenger', 'reviewer', 'integrator']) {
  const resolved = resolveRoleTierLabel(`tier:${requiredRole}:standard`, registry)
  expect(`resolves every registry role (${requiredRole})`, resolved.ok === true)
}

process.exit(failures === 0 ? 0 : 1)
NODE

echo "agent registry mutation tests OK"
