#!/usr/bin/env bash
# Validate the v2 portable policy and its dogfood twin.
set -euo pipefail

# Reject invalid root policies before paying for the full Copier matrix.
node scripts/devflow-policy.mjs resolve \
    --policy .devflow.toml \
    --registry agent-registry.json \
    --taskfile-dir . \
    --json >/dev/null

vendored_corpus="$(mktemp "${TMPDIR:-/tmp}/vendored-corpus.XXXXXX")"
unsupported_v2_case="$(mktemp)"
unsupported_v2_output="$(mktemp)"
trap 'rm -f "$vendored_corpus" "$unsupported_v2_case" "$unsupported_v2_output"' EXIT

python3 - "$vendored_corpus" <<'PY'
import itertools, json, pathlib, re, shutil, subprocess, sys, tempfile, tomllib

root = pathlib.Path.cwd()
roles = {"orchestrator", "implementer", "challenger", "reviewer", "integrator"}
stages = {"implement", "challenge", "review", "integration"}
# harmon-init#1571: [stage.integration].review_trigger, the one scalar stage key.
review_triggers = ["after-ci", "with-push", "after-ci-first"]
# The shipped policies declare the canonical ladder (ADR 2026-12-20); `local`
# is the deprecated alias of `micro`, still accepted by the schema and readers.
tiers = ["micro", "economy", "standard", "frontier", "apex"]
tier_alias = "local"
# ADR 2026-09-30 D2/D4: [tier.matrix] rows are Complexity, columns Risk.
complexities = ["xs", "s", "m", "l", "xl"]
risks = ["trivial", "low", "medium", "high", "critical"]

def fail(message):
    print(f"FAIL: {message}", file=sys.stderr)
    raise SystemExit(1)

# Validate the complete document, including unrelated definitions. This small
# offline validator covers the policy schema vocabulary, refusing unknown keys.
def validate_schema(value, spec, schema, where="$"):
    if isinstance(spec, bool):
        if not spec: raise ValueError(f"{where}: false schema")
        return
    supported = {"$schema", "$id", "$defs", "$ref", "title", "description", "type", "const", "enum",
                 "required", "properties", "additionalProperties", "minProperties", "items", "minItems", "maxItems",
                 "uniqueItems", "minLength", "maxLength", "pattern", "minimum", "maximum", "exclusiveMinimum",
                 "allOf", "anyOf", "oneOf", "not", "if", "then", "else"}
    unknown = set(spec) - supported
    if unknown: raise RuntimeError(f"unsupported schema keywords: {unknown}")
    def check(v, rule, path=where): validate_schema(v, rule, schema, path)
    def matches(rule):
        try: check(value, rule); return True
        except ValueError: return False
    if "$ref" in spec:
        ref = spec["$ref"]
        if not ref.startswith("#/"): raise RuntimeError(f"non-local schema ref: {ref}")
        target = schema
        for key in ref[2:].split("/"): target = target[key.replace("~1", "/").replace("~0", "~")]
        check(value, target)
    types = {"object": isinstance(value, dict), "array": isinstance(value, list),
             "string": isinstance(value, str), "boolean": isinstance(value, bool),
             "integer": (isinstance(value, int) and not isinstance(value, bool)) or (isinstance(value, float) and value.is_integer()),
             "number": isinstance(value, (int, float)) and not isinstance(value, bool), "null": value is None}
    if "type" in spec and not types[spec["type"]]: raise ValueError(f"{where}: expected {spec['type']}")
    if "const" in spec and value != spec["const"]: raise ValueError(f"{where}: const mismatch")
    if "enum" in spec and value not in spec["enum"]: raise ValueError(f"{where}: enum mismatch")
    for rule in spec.get("allOf", []): check(value, rule)
    if "anyOf" in spec and not any(matches(r) for r in spec["anyOf"]): raise ValueError(f"{where}: anyOf")
    if "oneOf" in spec and sum(matches(r) for r in spec["oneOf"]) != 1: raise ValueError(f"{where}: oneOf")
    if "not" in spec and matches(spec["not"]): raise ValueError(f"{where}: not")
    if "if" in spec: check(value, spec.get("then" if matches(spec["if"]) else "else", {}))
    if types["object"]:
        if len(value) < spec.get("minProperties", 0): raise ValueError(f"{where}: minProperties")
        for key in spec.get("required", []):
            if key not in value: raise ValueError(f"{where}: missing required {key}")
        for key, item in value.items():
            rule = spec.get("properties", {}).get(key, spec.get("additionalProperties", True))
            check(item, rule, f"{where}.{key}")
    if types["array"]:
        if len(value) < spec.get("minItems", 0): raise ValueError(f"{where}: minItems")
        if len(value) > spec.get("maxItems", float("inf")): raise ValueError(f"{where}: maxItems")
        if spec.get("uniqueItems") and len({json.dumps(v, sort_keys=True) for v in value}) != len(value):
            raise ValueError(f"{where}: uniqueItems")
        for i, item in enumerate(value): check(item, spec.get("items", {}), f"{where}[{i}]")
    if types["string"]:
        if not spec.get("minLength", 0) <= len(value) <= spec.get("maxLength", float("inf")):
            raise ValueError(f"{where}: string length")
        if "pattern" in spec:
            pattern = spec["pattern"]
            if r"\p{" in pattern:
                # JSON Schema uses ECMAScript Unicode properties, absent from Python re.
                match = subprocess.check_output(
                    ["node", "-e", """const [pattern, text] = JSON.parse(require('node:fs').readFileSync(0))
                    console.log(new RegExp(pattern, 'u').test(text))"""],
                    input=json.dumps([pattern, value]), text=True).strip() == "true"
            else:
                match = re.search(pattern, value)
            if not match: raise ValueError(f"{where}: pattern")
    if types["number"]:
        if not spec.get("minimum", -float("inf")) <= value <= spec.get("maximum", float("inf")):
            raise ValueError(f"{where}: numeric bounds")
        if "exclusiveMinimum" in spec and value <= spec["exclusiveMinimum"]: raise ValueError(f"{where}: exclusiveMinimum")

schema = json.loads((root / ".devflow.schema.json").read_text())
# TOML values are converted through JSON so this exercises the published schema.
validate_schema(json.loads(json.dumps(tomllib.loads((root / ".devflow.toml").read_text()))), schema, schema)

# Run the same structural cases against the shipped schema and the root reader.
integration = schema["$defs"]["integration_stage_profile"]
notice = {"actor_id": 424242, "surface": "review", "body": " [Build]\n*queued* "}
workflow = ".github/workflows/ready.yml"
long_path = ".github/workflows/" + "x" * (255 - len(".github/workflows/.yaml")) + ".yaml"
notices = [{**notice, "actor_id": i} for i in range(1, 18)]
workflows = [f".github/workflows/{i}.yml" for i in range(17)]
valid = [
    {"notices": [notice], "workflows": [workflow]},
    {"notices": [], "workflows": []}, {"notices": []}, {"workflows": []},
    {"notices": notices[:16], "workflows": workflows[:16]},
    {"notices": [{**notice, "actor_id": 9007199254740991, "surface": "comment", "body": "^a.*$"}]},
    {"notices": [{**notice, "body": "🚀" * 2048}, {**notice, "body": "*"}]},
    {"workflows": [long_path, ".github/workflows/2-X_ready.1.yaml"]},
    {"notices": [{**notice, "body": "\t界\n"}, {**notice, "body": "👩‍💻"}]},
]
invalid = [
    ("expected_activity", {}), ("expected_activity", []), ("extra", {"workflows": [], "extra": 1}),
    ("notices", {"notices": notice}), ("workflows", {"workflows": workflow}),
    ("notices", {"notices": notices}), ("workflows", {"workflows": workflows}),
    ("notices", {"notices": [notice, dict(reversed(list(notice.items())))]}),
    ("workflows", {"workflows": [workflow, workflow]}), ("notices", {"notices": [None]}),
    ("workflows", {"workflows": [1]}),
]
for field, values in {
    "actor_id": ["example[bot]", "424242", 0, -1, 1.5, True, 9007199254740992],
    "surface": ["inline", "COMMENTED", 1],
    "body": ["", " \n\t", "\u00a0\u200b\ufeff", "\u0300", "\u2800", "\u3164", "🚀" * 2049, {"pattern": ".*"}, 1],
    "pattern": [".*"], "regex": ["^x"], "state": ["APPROVED"], "verdict": ["pass"],
}.items():
    for value in values:
        invalid.append((field, {"notices": [{**notice, field: value}]}))
for code in [*range(32), *range(127, 160), 0x61c, 0x200e, 0x200f, *range(0x202a, 0x202f), *range(0x2066, 0x206a)]:
    if code not in (9, 10):
        invalid.append(("body", {"notices": [{**notice, "body": "a" + chr(code) + "b"}]}))
for field in notice:
    invalid.append((field, {"notices": [{k: v for k, v in notice.items() if k != field}]}))
for path in ["", "ready.yml", "/" + workflow, workflow + "\n", workflow + "@main", long_path.replace("x", "xx", 1)]:
    invalid.append(("workflows", {"workflows": [path]}))
for name in ["../x.yml", "sub/x.yml", ".yml", "x.txt", "x\\y.yml", "*.yml", "a?.yml", "[ab].yml",
             "{a,b}.yml", "x\n.yml", "x\x00.yml", "x\x7f.yml", "a b.yml", "a@b.yml",
             ".x.yml", "_x.yml", "-x.yml", "x+y.yml", "é.yaml"]:
    invalid.append(("workflows", {"workflows": [".github/workflows/" + name]}))
for table in valid:
    validate_schema({"expected_activity": table}, integration, schema)
for field, table in invalid:
    try: validate_schema({"expected_activity": table}, integration, schema)
    except ValueError as error:
        if field not in str(error): fail(f"expected {field} refusal, got {error}")
    else: fail(f"schema accepted invalid expected_activity {field}: {table}")
for stage in stages - {"integration"}:
    try: validate_schema({"expected_activity": valid[0]}, schema["$defs"]["stage_profiles"]["properties"][stage], schema, stage)
    except ValueError as error:
        if "expected_activity" not in str(error): fail(str(error))
    else: fail(f"{stage} accepted expected_activity")

subprocess.run(["node", "--input-type=module", "-e", r"""
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync } from 'node:fs'
import { parseToml } from './scripts/lib/toml-lite.mjs'
import * as root from './scripts/devflow-policy.mjs'
import * as vendored from './.claude/skills/dev-flow-support/assets/devflow-policy.mjs'
const {valid, invalid} = JSON.parse(readFileSync(0, 'utf8'))
const base = parseToml(readFileSync('.devflow.toml', 'utf8'))
function configured(table, stage = 'integration') {
  const doc = structuredClone(base)
  doc.stage[stage].expected_activity = table
  return doc
}

// Only a pre-#1532 pin's exact refusal changes the corpus and reader selection.
const corpus = JSON.parse(readFileSync('.devflow-conformance-v2.json', 'utf8'))
const readers = [root]
try {
  const policy = vendored.resolvePolicy(configured({workflows: ['.github/workflows/ready.yml']}))
  assert.deepEqual(policy.stages.integration.expected_activity, {notices: [], workflows: ['.github/workflows/ready.yml']})
  readers.push(vendored)
} catch (error) {
  if (!(error instanceof vendored.PolicyError) ||
      error.message !== '[stage.integration] has invalid keys; unsupported: expected_activity') throw error
  for (const name of ['expected-activity-resolves', 'self-edit-cannot-widen-expected-activity',
                      'expected-activity-wrong-notice-key-is-refused']) {
    const test = corpus.cases.find(c => c.name === name)
    test.expect = {exit: 1, error_diagnostics: [{code: 'unsupported_key', subject: '[stage.integration].expected_activity'}]}
  }
}
writeFileSync(process.argv[1], JSON.stringify(corpus))

for (const {PolicyError, resolvePolicy, resolveAbsentPolicy} of readers) {
  const ordinary = resolvePolicy(structuredClone(base))
  for (const policy of [ordinary, resolveAbsentPolicy()]) {
    assert.ok(!Object.hasOwn(policy.stages.integration, 'expected_activity'))
  }
  for (const table of valid) {
    const result = resolvePolicy(configured(table))
    assert.deepEqual(result.stages.integration.expected_activity, {notices: [], workflows: [], ...table})
    delete result.stages.integration.expected_activity
    assert.deepEqual(result, ordinary)
  }
  for (const [field, table] of invalid) {
    assert.throws(() => resolvePolicy(configured(table)),
      e => e instanceof PolicyError && e.message.includes('expected_activity') && e.message.includes(field), field)
  }
  for (const stage of ['implement', 'challenge', 'review']) {
    assert.throws(() => resolvePolicy(configured(valid[0], stage)), /expected_activity/)
  }
  const governing = resolvePolicy(base, {mergeBaseDoc: base})
  assert.equal(governing.source, 'merge-base')
  assert.ok(!Object.hasOwn(governing.stages.integration, 'expected_activity'))
  assert.deepEqual(resolvePolicy(configured(valid[0]), {mergeBaseDoc: base}), governing)
  const doc = configured(valid[0])
  const finder = doc.stage.integration.finder[0]
  finder.completion.actor_id = valid[0].notices[0].actor_id
  const actorError = e => e instanceof PolicyError && /\bexpected_activity\.notices\[0\]\.actor_id\b/.test(e.message)
  finder.gates = true
  assert.throws(() => resolvePolicy(doc), actorError)
  delete finder.gates
  assert.throws(() => resolvePolicy(doc), actorError)
  finder.gates = false
  resolvePolicy(doc)
}
assert.throws(() => root.resolvePolicy({...base, schema_version: 3}), /not schema_version 2/)
""", sys.argv[1]], input=json.dumps({"valid": valid, "invalid": invalid}), text=True, check=True)
print("expected_activity schema and reader cases OK")

# [review_guidelines] (harmon-init#1530): the schema refuses the same inputs
# scripts/devflow-policy.mjs refuses — unknown keys, both sources, an unsafe
# `file` (absolute, option-like, a `..` segment, a backslash or NUL, over 255),
# over-length text/focus — and accepts the shipped and the inline shapes.
rg_schema = schema["$defs"]["review_guidelines"]
if schema["properties"].get("review_guidelines") != {"$ref": "#/$defs/review_guidelines"} or rg_schema.get("additionalProperties") is not False:
    fail("v2 schema must close [review_guidelines] and reference it from the top level")
if "review_guidelines" in schema["required"]: fail("v2 schema must keep [review_guidelines] optional")
for table in [{}, {"file": "docs/review-guidelines.md"}, {"file": ".github/review.md"}, {"file": "a..b/notes.md"},
              {"text": "inline"}, {"file": "docs/review-guidelines.md", "challenge_focus": "", "review_focus": "x"}]:
    try: validate_schema(table, rg_schema, schema, "[review_guidelines]")
    except ValueError as err: fail(f"schema refused a valid [review_guidelines] table {table}: {err}")
for table in [{"file": "docs/review-guidelines.md", "surprise": True}, {"file": "docs/review-guidelines.md", "text": "both"},
              {"file": 42}, {"text": ["x"]}, {"file": ""}, {"text": ""}, {"file": "/etc/passwd"}, {"file": "-rf"},
              {"file": "../outside.md"}, {"file": "docs/../../outside.md"}, {"file": "docs/.."}, {"file": "docs\\review.md"},
              {"file": "docs/review\x00.md"}, {"file": "a" * 253 + ".md"}, {"text": "x" * (16 * 1024 + 1)},
              {"challenge_focus": "x" * 2049}, {"review_focus": "x" * 2049}]:
    try: validate_schema(table, rg_schema, schema, "[review_guidelines]")
    except ValueError: continue
    fail(f"schema accepted an invalid [review_guidelines] table {str(table)[:80]}")
print("[review_guidelines] schema cases OK")

# [session_defaults] (harmon-init#2290 / harmon-devkit#2511, #2524): the schema
# must accept the optional table and every valid value while refusing unknown
# keys, out-of-range bounds, duplicate or approval-weakening always_ask lists,
# and invalid teardown_after_merge pairings (worktrees = false without
# branches = false).
expected_session_defaults = {
    "dispatch_order": "orchestrator-choice",
    "refill_freed_slot": True,
    "mid_session_additions": "same-milestone",
    "on_usage_limit": "pause-until-reset",
    "follow_up_filing": "required-only",
    "always_ask": ["scope-changes", "cap-overrides"],
    "lane_permission_prompts": "single-approval-only",
    "escalation_channel": "push-notification",
    "teardown_after_merge": {"branches": True, "worktrees": True, "tabs": True},
    "run_retro": True,
    "status_board_cadence_minutes": 30,
    "status_board_style": "combined",
}
sd_schema = schema["$defs"]["session_defaults"]
if schema["properties"].get("session_defaults") != {"$ref": "#/$defs/session_defaults"} or sd_schema.get("additionalProperties") is not False:
    fail("v2 schema must close [session_defaults] and reference it from the top level")
if "session_defaults" in schema["required"]:
    fail("v2 schema must keep [session_defaults] optional")
for table in [
    {},
    expected_session_defaults,
    {"dispatch_order": "highest-impact", "status_board_cadence_minutes": 1},
    {"status_board_cadence_minutes": 30.0},
    {"status_board_cadence_minutes": 1440, "always_ask": ["scope-changes", "cap-overrides", "fence-expansions"]},
    {"teardown_after_merge": {}},
    {"teardown_after_merge": {"branches": False, "worktrees": False}},
    {"teardown_after_merge": {"branches": False, "worktrees": True, "tabs": False}},
]:
    try: validate_schema(table, sd_schema, schema, "[session_defaults]")
    except ValueError as err: fail(f"schema refused a valid [session_defaults] table {table}: {err}")
for table in [
    {"surprise": True},
    {"end_condition": "slate-done"},
    {"end_merge_ready_count": 3},
    {"end_wall_clock_minutes": 120},
    {"dispatch_order": "random"},
    {"refill_freed_slot": "yes"},
    {"mid_session_additions": "always"},
    {"on_usage_limit": "ignore"},
    {"follow_up_filing": "never"},
    {"always_ask": []},
    {"always_ask": ["scope-changes"]},
    {"always_ask": ["cap-overrides", "fence-expansions"]},
    {"always_ask": ["scope-changes", "cap-overrides", "scope-changes"]},
    {"always_ask": ["scope-changes", "cap-overrides", "unknown"]},
    {"lane_permission_prompts": "auto-approve-all"},
    {"escalation_channel": "none"},
    {"teardown_after_merge": {"worktrees": False}},
    {"teardown_after_merge": {"branches": True, "worktrees": False}},
    {"teardown_after_merge": {"extra": True}},
    {"teardown_after_merge": {"branches": "yes"}},
    {"run_retro": 1},
    {"status_board_cadence_minutes": 0},
    {"status_board_cadence_minutes": 1441},
    {"status_board_cadence_minutes": 1.5},
    {"status_board_cadence_minutes": True},
    {"status_board_style": "json"},
]:
    try: validate_schema(table, sd_schema, schema, "[session_defaults]")
    except ValueError: continue
    fail(f"schema accepted an invalid [session_defaults] table {table}")
for rel_path in [
    ".devflow.schema.json",
    "template/.devflow.schema.json",
    ".devflow.toml",
    "template/.devflow.toml.jinja",
    "AGENTS.md",
    "template/AGENTS.md.jinja",
    "docs/guides/devflow.md",
    "template/docs/guides/devflow.md",
]:
    content = (root / rel_path).read_text()
    for retired in ("end_condition", "end_merge_ready_count", "end_wall_clock_minutes"):
        if retired in content:
            fail(f"{rel_path} must not mention retired session key {retired}")
print("[session_defaults] schema and retired-key checks OK")

# Gate budget and concurrency keys (harmon-init#2291 / harmon-devkit#2502):
# [rounds.*].full_gate_runs and [gates].max_concurrent_full_gates are optional
# bounded integers in 1..100; absent = unbounded.
round_schema = schema["$defs"]["round_profile"]
gates_schema = schema["properties"]["gates"]
if round_schema["properties"].get("full_gate_runs") != {"type": "integer", "minimum": 1, "maximum": 100}:
    fail("v2 schema must define [rounds.*].full_gate_runs as integer 1..100")
if "full_gate_runs" in round_schema["required"]:
    fail("v2 schema must keep [rounds.*].full_gate_runs optional")
if gates_schema["properties"].get("max_concurrent_full_gates") != {"type": "integer", "minimum": 1, "maximum": 100}:
    fail("v2 schema must define [gates].max_concurrent_full_gates as integer 1..100")
if "max_concurrent_full_gates" in gates_schema["required"]:
    fail("v2 schema must keep [gates].max_concurrent_full_gates optional")
if "max_concurrent_full_gates" in schema["$defs"]["run_gate_overrides"]["properties"]:
    fail("v2 schema must not admit max_concurrent_full_gates under [run.<name>.gates]")
sample_round = {"challenge": 1, "review": 1, "integration": 1, "remediation": 1, "min_rounds": 1, "wall_clock_min": 60}
sample_gates = {"round_code": "verify", "round_docs": "check", "secret_scan": "security:secrets", "pre_pr": "security", "docs_only_paths": ["docs/**"]}
for ok_val in (1, 1.0, 50, 100):
    try:
        validate_schema({**sample_round, "full_gate_runs": ok_val}, round_schema, schema, "[rounds.sample]")
        validate_schema({**sample_gates, "max_concurrent_full_gates": ok_val}, gates_schema, schema, "[gates]")
    except ValueError as err:
        fail(f"schema refused valid gate-budget value {ok_val!r}: {err}")
for bad_val in (0, -1, 101, 1.5, "1", True, None):
    for label, candidate, target_schema in (
        ("full_gate_runs", {**sample_round, "full_gate_runs": bad_val}, round_schema),
        ("max_concurrent_full_gates", {**sample_gates, "max_concurrent_full_gates": bad_val}, gates_schema),
    ):
        try:
            validate_schema(candidate, target_schema, schema, label)
        except ValueError:
            continue
        fail(f"schema accepted invalid {label} value {bad_val!r}")
for value in ("ask", "lighter-gate"):
    validate_schema({**sample_gates, "after_red_full_gate": value}, gates_schema, schema, "[gates]")
for value in ("skip", True):
    try: validate_schema({**sample_gates, "after_red_full_gate": value}, gates_schema, schema, "[gates]")
    except ValueError: continue
    fail(f"schema accepted invalid after_red_full_gate value {value!r}")
if "after_red_full_gate" in schema["$defs"]["run_gate_overrides"]["properties"]:
    fail("schema must refuse after_red_full_gate under [run.<name>.gates]")
print("gate-budget schema cases OK")

for rel in ("AGENTS.md", "template/AGENTS.md.jinja", "docs/guides/devflow.md", "template/docs/guides/devflow.md"):
    prose = " ".join((root / rel).read_text().split())
    if "[gates].after_red_full_gate" not in prose or "a lighter gate never clears it" in prose:
        fail(f"{rel}: refer to the policy for fixes after a red full gate")

floor_match = re.search(r'^_min_harmon_devkit_skills: "v(\d+)\.(\d+)\.(\d+)"$', (root / "copier.yml").read_text(), re.M)
if not floor_match or tuple(map(int, floor_match.groups())) < (0, 83, 1):
    fail("[session_defaults] without retired end-condition keys requires harmon-devkit skills v0.83.1 or newer")

taskfile = (root / "Taskfile.yml").read_text()
registry = json.loads((root / "agent-registry.json").read_text())
families = {row["slug"] for row in registry["families"]}
harnesses = {row["slug"] for row in registry["harnesses"]}
finders = {row["slug"] for row in registry["finders"]}

template_path = root / "template/.devflow.toml.jinja"
if not template_path.is_file(): fail("template/.devflow.toml.jinja is missing")
if (root / "template/.devflow.toml").exists(): fail("unrendered template/.devflow.toml shadows the Jinja policy")

reviewer_options = {
    "use_codex_cloud_review": "codex-cloud", "use_claude_review": "claude",
    "use_greptile": "greptile", "use_coderabbit": "coderabbit-cloud",
    "use_gemini_code_assist": "gemini",
}
policy_text = {"root .devflow.toml": (root / ".devflow.toml").read_text()}
render_options = {}
# Exercise actual Copier question validation, Jinja and filename inclusion for
# the complete 2^5 reviewer matrix. Isolate only the artifacts under test;
# full-project profiles remain the responsibility of test:template:all.
with tempfile.TemporaryDirectory() as tmp:
    source = pathlib.Path(tmp) / "source"
    source.mkdir()
    shutil.copy(root / "copier.yml", source / "copier.yml")
    for rel in ["template/.devflow.toml.jinja", "template/agent-registry.json.jinja",
                "template/label-registry.json", "template/.devflow.schema.json",
                "template/.github/workflows/[% if use_claude_review %]claude-review.yml[% endif %].jinja"]:
        target = source / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(root / rel, target)
    cases = [dict(zip(reviewer_options, bits)) for bits in itertools.product([False, True], repeat=5)]
    cases.append({**dict.fromkeys(reviewer_options, False), "use_codex_review": False})
    for i, options in enumerate(cases):
        options = {"use_codex_review": True, **options}
        dest = pathlib.Path(tmp) / f"render-{i}"
        args = ["copier", "copy", "--trust", "--defaults", "--skip-tasks", "--vcs-ref=HEAD", "--data", "project_name=finder-matrix",
                "--data", "claude_review_actor_id=295644852",
                "--data", "claude_review_actor_login=evanharmon1-ci[bot]"]
        for key, enabled in options.items(): args += ["--data", f"{key}={str(enabled).lower()}"]
        run = subprocess.run([*args, str(source), str(dest)], text=True, capture_output=True)
        if run.returncode: fail(f"reviewer matrix {options}: {run.stderr}")
        label = f"template matrix {i}"
        policy_text[label] = (dest / ".devflow.toml").read_text()
        render_options[label] = options
        cfg = tomllib.loads(policy_text[label])
        rendered_schema = json.loads((dest / ".devflow.schema.json").read_text())
        validate_schema(json.loads(json.dumps(cfg)), rendered_schema, rendered_schema, label)
        entries = cfg["stage"]["integration"].get("finder", [])
        expected = [slug for option, slug in reviewer_options.items() if options[option]]
        if [entry["id"] for entry in entries] != expected: fail(f"{label}: incorrect enabled finder entries")
        if (dest / ".github/workflows/claude-review.yml").exists() != options["use_claude_review"]:
            fail(f"{label}: Claude workflow does not honor opt-in")
        rendered_registry = json.loads((dest / "agent-registry.json").read_text())
        by_id = {entry["slug"]: entry for entry in rendered_registry["finders"]}
        for entry in entries:
            if entry["id"] != "codex-cloud" and entry.get("gates") is not False:
                fail(f"{label}: {entry['id']} must set gates=false until harmon-devkit's lifecycle counts every reviewer (evanharmon1/harmon-devkit#1819)")
            if int(by_id[entry["id"]]["trusted_actor_id"]) != entry["completion"]["actor_id"]:
                fail(f"{label}: policy and registry actor identity disagree")
            if by_id[entry["id"]]["collection"]["trigger"]["body"] != entry["trigger"]:
                fail(f"{label}: policy and registry trigger disagree")
        labels = {v["value"]: v for family in json.loads((dest / "label-registry.json").read_text())["families"] for v in family["values"]}
        if not {"parked", "merge-ready"} <= labels.keys(): fail(f"{label}: missing delivery labels")
        if labels["needs-review"]["description"] != "An agent still owes review work on the delivery PR": fail(f"{label}: stale review label")
    for missing in ("claude_review_actor_id", "claude_review_actor_login"):
        args = ["copier", "copy", "--trust", "--defaults", "--skip-tasks", "--vcs-ref=HEAD", "--data", "project_name=finder-matrix",
                "--data", "use_claude_review=true", "--data", f"{missing}="]
        other = "claude_review_actor_login" if missing.endswith("_id") else "claude_review_actor_id"
        value = "evanharmon1-ci[bot]" if other.endswith("_login") else "295644852"
        run = subprocess.run([*args, "--data", f"{other}={value}", str(source), str(pathlib.Path(tmp) / missing)], text=True, capture_output=True)
        if run.returncode == 0 or "CLAUDE REVIEW requires" not in run.stderr:
            fail(f"Claude opt-in must clearly refuse missing {missing}: {run.stderr}")
    default_dest = pathlib.Path(tmp) / "defaults"
    run = subprocess.run(["copier", "copy", "--trust", "--defaults", "--skip-tasks", "--vcs-ref=HEAD", "--data", "project_name=finder-matrix", str(source), str(default_dest)], text=True, capture_output=True)
    if run.returncode or (default_dest / ".github/workflows/claude-review.yml").exists(): fail("Claude review must default off")
print("Copier reviewer matrix: all 32 combinations, local opt-out, default-off and identity refusals passed")
parsed = {}
for rel, text in policy_text.items():
    cfg = tomllib.loads(text)
    parsed[rel] = cfg
    manifest_rel = "template/label-registry.json" if rel.startswith("template ") else "label-registry.json"
    manifest = json.loads((root / manifest_rel).read_text())
    if cfg.get("schema_version") != 2:
        fail(f"{rel}: schema_version=2 is required; migrate legacy v1 configuration")
    expected = {"schema_version", "default_rigor", "default_strategy", "rigor_order", "tier_order", "rigor", "rounds", "breadth", "run", "gates", "convergence", "role", "stage", "strategy"}
    extra = set(cfg) - expected - {"spend", "tier", "review_guidelines", "session_defaults"}
    if extra: fail(f"{rel}: unsupported top-level keys: {sorted(extra)}")
    if cfg.get("session_defaults") != expected_session_defaults:
        fail(f"{rel}: [session_defaults] drifted from documented defaults")
    if "tier" in cfg:
        if set(cfg["tier"]) != {"matrix"}: fail(f"{rel}: [tier] may hold only [tier.matrix], got {sorted(cfg['tier'])}")
        matrix = cfg["tier"]["matrix"]
        if not isinstance(matrix, dict) or set(matrix) != set(complexities): fail(f"{rel}: [tier.matrix] rows must be exactly {complexities}")
        for complexity, row in matrix.items():
            if not isinstance(row, dict) or set(row) != set(risks): fail(f"{rel}: [tier.matrix].{complexity} columns must be exactly {risks}")
            for risk, cell in row.items():
                if cell not in tiers: fail(f"{rel}: [tier.matrix].{complexity}.{risk} must be a tier_order rung, got {cell!r}")
    if set(cfg["rigor_order"]) != set(cfg["rigor"]): fail(f"{rel}: rigor_order must permute rigor tables")
    if cfg["tier_order"] != tiers: fail(f"{rel}: tier_order must be {tiers}")
    if cfg["default_rigor"] not in cfg["rigor"] or cfg["default_strategy"] not in cfg["strategy"]: fail(f"{rel}: invalid defaults")
    rigor_family = next((family for family in manifest["families"] if family["family"] == "rigor"), None)
    if rigor_family is None: fail(f"{manifest_rel}: missing rigor label family")
    label_rigor = {row["value"]: row["description"] for row in rigor_family["values"]}
    if list(label_rigor) != cfg["rigor_order"]: fail(f"{manifest_rel}: rigor labels must follow rigor_order")
    for value, description in label_rigor.items():
        if description != cfg["rigor"][value]["description"]:
            fail(f"{manifest_rel}: rigor:{value} description drifted from {rel}")
    for name, profile in cfg["rigor"].items():
        required = {"rounds", "breadth", "orchestrator_tier", "implementer_tier", "challenger_tier", "reviewer_tier", "integrator_tier", "tier_escalation", "description"}
        optional = {"convergence", "spend"}
        if not required <= set(profile) or set(profile) - required - optional: fail(f"{rel}: rigor.{name} has invalid keys")
        if profile["rounds"] not in cfg["rounds"] or profile["breadth"] not in cfg["breadth"]: fail(f"{rel}: rigor.{name} references missing policy")
        if "spend" in profile and profile["spend"] not in cfg.get("spend", {}): fail(f"{rel}: rigor.{name} references missing spend policy")
        if any(profile[key] not in tiers for key in required if key.endswith("_tier")): fail(f"{rel}: rigor.{name} has unknown tier")
    for name, rounds in cfg["rounds"].items():
        if set(rounds) != {"challenge", "review", "integration", "remediation", "min_rounds", "wall_clock_min"}: fail(f"{rel}: rounds.{name} has invalid keys")
        if any(not isinstance(v, int) or v < 0 for key, v in rounds.items() if key != "wall_clock_min"): fail(f"{rel}: rounds.{name} caps/floor must be non-negative integers")
        if not isinstance(rounds["wall_clock_min"], int) or rounds["wall_clock_min"] < 1: fail(f"{rel}: rounds.{name}.wall_clock_min must be a positive integer")
        if rounds["min_rounds"] > min(rounds["challenge"], rounds["review"]): fail(f"{rel}: rounds.{name}.min_rounds exceeds a confidence-stage cap")
    for name, breadth in cfg["breadth"].items():
        if set(breadth) != {"max_agent_runs", "max_parallel_agents", "max_in_flight"}: fail(f"{rel}: breadth.{name} has invalid keys")
        if any(not isinstance(v, int) or v < 1 for v in breadth.values()): fail(f"{rel}: breadth.{name} must use positive integers")
        if breadth["max_in_flight"] < breadth["max_parallel_agents"]: fail(f"{rel}: breadth.{name} in-flight ceiling is below parallel ceiling")
    if cfg["breadth"].get("fleet") != {"max_agent_runs": 30, "max_parallel_agents": 5, "max_in_flight": 15}: fail(f"{rel}: fleet breadth drifted")
    if cfg["run"].get("standardize-repo") != {"rigor": "standard", "breadth": "fleet", "strategy": "orchestrate"}: fail(f"{rel}: standardize-repo run drifted")
    for key in ("round_code", "round_docs", "secret_scan", "pre_pr"):
        value = cfg["gates"].get(key)
        if not isinstance(value, str) or " " in value or "/" in value or not re.search(rf"^  {re.escape(value)}:", taskfile, re.M): fail(f"{rel}: gates.{key} must be a Taskfile target")
    if not cfg["gates"].get("docs_only_paths"): fail(f"{rel}: docs_only_paths must be non-empty")
    if "max_concurrent_full_gates" in cfg["gates"]:
        fail(f"{rel}: shipped default must leave gates.max_concurrent_full_gates unset (unbounded)")
    if "after_red_full_gate" in cfg["gates"]:
        fail(f"{rel}: shipped default must leave gates.after_red_full_gate unset (ask)")
    if set(cfg["role"]) != roles: fail(f"{rel}: role tables must match registry roles")
    for role, value in cfg["role"].items():
        if value["tier"] not in tiers or not set(value["families"]) <= families or not set(value.get("harnesses", [])) <= harnesses: fail(f"{rel}: role.{role} has unresolved preferences")
    if set(cfg["stage"]) != stages: fail(f"{rel}: stage tables are incomplete")
    for name, value in cfg["stage"].items():
        for key, entries in value.items():
            if name == "integration" and key == "review_trigger":
                if entries not in review_triggers: fail(f"{rel}: stage.integration.review_trigger must be one of {review_triggers}")
                continue
            if name == "integration" and key == "finder":
                if not isinstance(entries, list) or not {entry["id"] for entry in entries} <= finders: fail(f"{rel}: invalid finder entries")
                continue
            if key not in {"finders", "finder_fallbacks", "pool"} or not isinstance(entries, list): fail(f"{rel}: stage arrays must be monomorphic")
            universe = harnesses if key == "pool" else finders
            if not set(entries) <= universe: fail(f"{rel}: stage.{name}.{key} contains unknown slugs")
    conv = cfg["convergence"]
    if set(conv) != {"converged", "diverging"}: fail(f"{rel}: convergence requires composed converged/diverging predicates")

canonical = parsed["root .devflow.toml"]
all_on = next(label for label, options in render_options.items() if all(options.values()))
if policy_text[all_on] != policy_text["root .devflow.toml"]:
    fail("root .devflow.toml must byte-match the fully opted-in template render")
for label, options in render_options.items():
    local_review = options["use_codex_review"]
    integration_review = options["use_codex_cloud_review"]
    cfg = parsed[label]
    for name, rounds in cfg["rounds"].items():
        expected = canonical["rounds"][name]
        for key in ("challenge", "review", "min_rounds"):
            want = expected[key] if local_review else 0
            if rounds[key] != want: fail(f"{label}: rounds.{name}.{key} must be {want}")
        want_integration = expected["integration"] if integration_review else 0
        if rounds["integration"] != want_integration:
            fail(f"{label}: rounds.{name}.integration must be {want_integration}")
    for stage in ("challenge", "review"):
        want = canonical["stage"][stage].get("finders", []) if local_review else []
        if cfg["stage"][stage].get("finders", []) != want:
            fail(f"{label}: stage.{stage}.finders does not honor use_codex_review")
    # The shipped timing is today's serial order on every render.
    if cfg["stage"]["integration"].get("review_trigger") != "after-ci":
        fail(f"{label}: stage.integration.review_trigger must ship as after-ci")
    if "expected_activity" in cfg["stage"]["integration"]:
        fail(f"{label}: expected_activity must be opt-in")

with tempfile.TemporaryDirectory() as tmp:
    for label, text in policy_text.items():
        path = pathlib.Path(tmp) / f"{len(list(pathlib.Path(tmp).iterdir()))}.toml"
        path.write_text(text)
        run = subprocess.run(
            ["node", ".claude/skills/dev-flow-support/assets/devflow-policy.mjs", "resolve", "--policy", str(path),
             "--registry", "agent-registry.json", "--taskfile-dir", ".", "--json"],
            text=True, capture_output=True,
        )
        if run.returncode != 0:
            fail(f"{label}: executable reader rejected rendered policy: {run.stderr.strip()}")
        named_run = subprocess.run(
            ["node", ".claude/skills/dev-flow-support/assets/devflow-policy.mjs", "resolve", "--policy", str(path),
             "--registry", "agent-registry.json", "--taskfile-dir", ".", "--run", "standardize-repo", "--json"],
            text=True, capture_output=True,
        )
        if named_run.returncode != 0:
            fail(f"{label}: vendored reader rejected standardize-repo run: {named_run.stderr.strip()}")
        named = json.loads(named_run.stdout)
        if named["breadth"].get("max_in_flight") != 15:
            fail(f"{label}: standardize-repo did not resolve fleet breadth")
        # harmon-init#1326: the base-merge exemption is DERIVED, so it must
        # track the charged ceiling on every render — 0 included. A repo that
        # opted out of cloud review has no reviewer to run an exempt cycle
        # against, so a positive exempt ceiling there would conjure cycles the
        # operator disabled; a render is the only place that case is reachable,
        # since no shipped level sets integration = 0.
        resolved_policy = json.loads(run.stdout)
        if resolved_policy.get("session_defaults") != expected_session_defaults:
            fail(f"{label}: vendored reader resolved unexpected session_defaults: {resolved_policy.get('session_defaults')}")
        if resolved_policy["stages"]["integration"].get("review_trigger") != "after-ci":
            fail(f"{label}: resolved stages.integration.review_trigger must be after-ci")
        resolved_rounds = resolved_policy["rounds"]
        if "integration_exempt" not in resolved_rounds:
            fail(f"{label}: resolved rounds must expose integration_exempt")
        if resolved_rounds["integration_exempt"] != resolved_rounds["integration"]:
            fail(
                f"{label}: rounds.integration_exempt ({resolved_rounds['integration_exempt']}) "
                f"must equal integration ({resolved_rounds['integration']})"
            )
        if resolved_rounds.get("full_gate_runs") is not None:
            fail(f"{label}: default rounds.full_gate_runs must resolve to null, got {resolved_rounds.get('full_gate_runs')!r}")
        if resolved_policy["gates"].get("max_concurrent_full_gates") is not None:
            fail(f"{label}: default gates.max_concurrent_full_gates must resolve to null, got {resolved_policy['gates'].get('max_concurrent_full_gates')!r}")

schema = json.loads((root / ".devflow.schema.json").read_text())
if schema["properties"]["schema_version"]["const"] != 2: fail("v2 schema const missing")
if schema["properties"].get("run", {}).get("$ref") != "#/$defs/run_profiles": fail("schema must accept named runs")
if schema["$defs"]["breadth_profile"]["properties"].get("max_in_flight") != {"type": "integer", "minimum": 1}: fail("schema must accept max_in_flight")
if schema["$defs"]["run_profile"]["properties"].get("gates", {}).get("$ref") != "#/$defs/run_gate_overrides": fail("schema must accept run gate overrides")
if schema["$defs"]["rigor_profile"]["properties"].get("convergence", {}).get("$ref") != "#/$defs/convergence_override": fail("v2 schema lacks per-rigor convergence overrides")
if schema["$defs"]["rigor_profile"]["properties"].get("spend", {}).get("type") != "string": fail("v2 schema lacks per-rigor spend pointers")
stage_schema = schema["$defs"]["stage_profiles"]
if schema["$defs"].get("review_trigger", {}).get("enum") != review_triggers: fail("v2 schema's review_trigger enum must be exactly after-ci, with-push, after-ci-first")
integration_schema = schema["$defs"].get("integration_stage_profile", {})
if stage_schema.get("properties", {}).get("integration", {}).get("$ref") != "#/$defs/integration_stage_profile" or integration_schema.get("additionalProperties") is not False or set(integration_schema.get("properties", {})) != {"finders", "finder_fallbacks", "pool", "review_trigger", "finder", "expected_activity"}: fail("unexpected v2 integration stage keys")
if "review_trigger" in schema["$defs"]["stage_profile"].get("properties", {}): fail("v2 schema must not admit review_trigger outside [stage.integration]")
if stage_schema.get("additionalProperties") is not False or set(stage_schema.get("required", [])) != stages or set(stage_schema.get("properties", {})) != stages: fail("v2 schema must close the exact four-stage catalog")
role_schema = schema["$defs"]["role_profiles"]
if role_schema.get("additionalProperties") is not False or set(role_schema.get("required", [])) != roles or set(role_schema.get("properties", {})) != roles: fail("v2 schema must close the exact five-role catalog")
if {row.get("$ref") for row in schema["$defs"]["convergence_expression"].get("oneOf", [])} != {"#/$defs/convergence_all", "#/$defs/convergence_any"}: fail("v2 schema must make convergence roots an exclusive all/any union")
if len(schema["$defs"]["convergence_item"].get("oneOf", [])) != 6: fail("v2 schema must make convergence items an exclusive predicate/all/any union")
for profile in ("stage_profile", "integration_stage_profile"):
    for key in ("finders", "finder_fallbacks", "pool"):
        if schema["$defs"][profile]["properties"][key].get("$ref") != "#/$defs/strings_allow_empty":
            fail(f"v2 schema must permit an explicit empty stage.{key} list ({profile})")
if "minItems" in schema["$defs"]["strings_allow_empty"]:
    fail("v2 schema's empty stage-list definition must not require minItems")
if schema["$defs"]["tier"].get("enum") != tiers + [tier_alias]: fail("v2 schema's tier enum must be exactly tier_order plus the deprecated local alias (no retired adaptive)")
if "deprecated" not in schema["$defs"]["tier"].get("description", ""): fail("v2 schema must describe local as a deprecated tier alias")
tier_schema = schema["properties"].get("tier", {})
if tier_schema.get("additionalProperties") is not False or tier_schema.get("required") != ["matrix"] or set(tier_schema.get("properties", {})) != {"matrix"}: fail("v2 schema must close [tier] to a required matrix")
if "tier" in schema["required"]: fail("v2 schema must keep [tier.matrix] optional (an absent matrix is indeterminate, not invalid)")
matrix_schema = schema["$defs"]["tier_matrix"]
if matrix_schema.get("additionalProperties") is not False or set(matrix_schema.get("required", [])) != set(complexities) or set(matrix_schema.get("properties", {})) != set(complexities): fail("v2 schema must close [tier.matrix] to the five Complexity rows")
row_schema = schema["$defs"]["tier_matrix_row"]
if row_schema.get("additionalProperties") is not False or set(row_schema.get("required", [])) != set(risks) or {key: value.get("$ref") for key, value in row_schema.get("properties", {}).items()} != {risk: "#/$defs/tier" for risk in risks}: fail("v2 schema must close each [tier.matrix] row to the five Risk columns of tier values")
print("devflow config v2 OK")
PY

python3 scripts/test-devflow-conformance.py \
    --fixture .devflow-conformance-v2.json \
    --config .devflow.toml
# The template ships no conformance file: a generated repository has no runner
# for one, and a copy of the v2 file, which can be older than the one here,
# reaches it with the vendored dev-flow-support package (harmon-init#1202). The
# pattern finds the name in every usual form, with or without its dot or a
# Copier condition around it.
shipped_conformance="$(find template -name '*devflow-conformance*')"
if [ -n "$shipped_conformance" ]; then
    echo "FAIL: the template must not ship a policy conformance file: $shipped_conformance" >&2
    exit 1
fi
python3 scripts/test-devflow-conformance.py \
    --fixture "$vendored_corpus" \
    --config .devflow.toml \
    --reader .claude/skills/dev-flow-support/assets/devflow-policy.mjs

jq '.cases[0].labels = ["rigor:standard"]' \
    .devflow-conformance-v2.json >"$unsupported_v2_case"
if python3 scripts/test-devflow-conformance.py \
    --fixture "$unsupported_v2_case" \
    --config .devflow.toml >"$unsupported_v2_output" 2>&1; then
    echo "FAIL: v2 conformance runner silently accepted an unsupported label input" >&2
    exit 1
fi
grep -q 'v2 reader does not support case input(s): labels' "$unsupported_v2_output" || {
    echo "FAIL: v2 conformance runner did not diagnose its unsupported input" >&2
    exit 1
}

# The absent-merge-base guard lives in the library, not only the CLI: a library
# caller (dev-flow-exit.mjs) must not get the built-in fallback without a branch
# policy. The conformance corpus drives the CLI, whose own pre-check exits first.
if ! node --input-type=module -e '
import { resolvePolicy, PolicyError } from "./scripts/devflow-policy.mjs"
try {
  resolvePolicy(null, { mergeBasePolicyAbsent: true })
} catch (err) {
  if (err instanceof PolicyError) process.exit(0)
  throw err
}
process.exit(1)
'; then
    echo "FAIL: resolvePolicy accepted an absent merge-base policy without a branch policy" >&2
    exit 1
fi

# Exercise the root reader's fleet/run contract, including dormant invalid profiles.
node --input-type=module <<'NODE'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { parseToml } from './scripts/lib/toml-lite.mjs'
import { resolvePolicy } from './scripts/devflow-policy.mjs'
import { createSchemaValidator } from './scripts/lib/json-schema-subset.mjs'
const base = parseToml(readFileSync('.devflow.toml', 'utf8'))
const clone = () => structuredClone(base)
let doc = clone()
let result = resolvePolicy(doc, { run: 'standardize-repo' })
assert.equal(result.breadth.policy, 'fleet')
assert.equal(result.breadth.max_in_flight, 15)
assert.equal(result.rigor.chosen_by, 'operator')
assert.equal(result.strategy.name, 'orchestrate')
doc = clone()
delete doc.breadth.standard.max_in_flight
assert.equal(resolvePolicy(doc).breadth.max_in_flight, doc.breadth.standard.max_parallel_agents)
for (const invalid of [0, 2, 3.5, '3']) {
  doc = clone()
  doc.breadth.standard.max_in_flight = invalid
  assert.throws(() => resolvePolicy(doc))
}
for (const change of [
  p => { p.run.bad = { rigor: 'missing', breadth: 'fleet', strategy: 'orchestrate' } },
  p => { p.run.bad = { rigor: 'standard', breadth: 'missing', strategy: 'orchestrate' } },
  p => { p.run.bad = { rigor: 'standard', breadth: 'fleet', strategy: 'missing' } },
  p => { p.run.bad = { rigor: 'standard', breadth: 'fleet', strategy: 'orchestrate', extra: true } },
  p => { p.run.bad = { rigor: 'standard', breadth: 'fleet', strategy: 'orchestrate', gates: { extra: 'check' } } },
  p => { p.run.bad = { rigor: 'standard', breadth: 'fleet', strategy: 'orchestrate', gates: {} } },
]) {
  doc = clone(); change(doc); assert.throws(() => resolvePolicy(doc))
}
doc = clone()
doc.run['standardize-repo'].gates = { round_code: 'check', docs_only_paths: ['docs/**'] }
result = resolvePolicy(doc, { run: 'standardize-repo' })
assert.equal(result.gates.round_code, 'check')
assert.equal(result.gates.secret_scan, doc.gates.secret_scan)
assert.deepEqual(result.gates.docs_only_paths, ['docs/**'])
assert.throws(() => resolvePolicy(doc, { run: 'standardize-repo', rigor: 'deep' }))
assert.equal(resolvePolicy(doc, { run: 'standardize-repo', rigor: 'deep', rigorSource: 'label' }).rigor.level, 'standard')
console.log('fleet and named run reader cases OK')
NODE

# [review_guidelines] (harmon-init#1530): the root reader validates and
# projects the table; the pinned devkit reader must keep ACCEPTING a policy
# that carries it (it projects nothing until harmon-devkit#1289 is pinned, and
# a refusal there would break every generated repository the template renders
# the table into). The schema and the reader refuse the same unsafe inputs.
node --input-type=module <<'JS'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { parseToml } from './scripts/lib/toml-lite.mjs'
import * as root from './scripts/devflow-policy.mjs'
import * as vendored from './.claude/skills/dev-flow-support/assets/devflow-policy.mjs'
const base = parseToml(readFileSync('.devflow.toml', 'utf8'))
const clone = () => structuredClone(base)
const shape = ['file', 'text', 'challenge_focus', 'review_focus']
// The shipped policy names the conventional file; absent table projects null.
let doc = clone()
assert.deepEqual(root.resolvePolicy(doc).review_guidelines,
  { file: 'docs/review-guidelines.md', text: null, challenge_focus: '', review_focus: '' })
assert.deepEqual(Object.keys(root.resolvePolicy(doc).review_guidelines), shape)
doc = clone(); delete doc.review_guidelines
assert.equal(root.resolvePolicy(doc).review_guidelines, null)
assert.equal(root.resolveAbsentPolicy().review_guidelines, null)
doc = clone(); doc.review_guidelines = {}
assert.deepEqual(root.resolvePolicy(doc).review_guidelines, { file: null, text: null, challenge_focus: null, review_focus: null })
doc = clone(); doc.review_guidelines = { text: 'Inline guidelines.', review_focus: 'tests first' }
assert.deepEqual(root.resolvePolicy(doc).review_guidelines, { file: null, text: 'Inline guidelines.', challenge_focus: null, review_focus: 'tests first' })
// A branch that edits the table does not choose its own guidelines: the
// merge-base copy governs, the same rule every other parameter follows.
const mergeBase = clone(); mergeBase.review_guidelines = { file: 'docs/base-guidelines.md' }
doc = clone(); doc.review_guidelines = { file: 'docs/branch-guidelines.md' }
assert.equal(root.resolvePolicy(doc, { mergeBaseDoc: mergeBase }).review_guidelines.file, 'docs/base-guidelines.md')
// The pinned reader tolerates every accepted shape (and projects nothing yet).
for (const table of [undefined, {}, { file: 'docs/review-guidelines.md' }, { text: 'Inline guidelines.', challenge_focus: 'x' }]) {
  doc = clone()
  if (table === undefined) delete doc.review_guidelines; else doc.review_guidelines = table
  const resolved = vendored.resolvePolicy(doc)
  assert.equal(resolved.rigor.level, 'standard')
  assert.ok(resolved.review_guidelines === undefined || resolved.review_guidelines === null || typeof resolved.review_guidelines === 'object')
}
// Refusals: unknown key, both sources, non-strings, empties, unsafe paths and
// over-length values — the same list the schema cases above refuse.
const refused = [
  { file: 'docs/review-guidelines.md', surprise: true },
  { file: 'docs/review-guidelines.md', text: 'both' },
  { file: 42 }, { text: ['x'] }, { challenge_focus: 1 }, { review_focus: false },
  { file: '' }, { text: '' },
  { file: '/etc/passwd' }, { file: '-rf' }, { file: '../outside.md' }, { file: 'docs/../../outside.md' }, { file: 'docs/..' },
  { file: 'docs\\review-guidelines.md' }, { file: 'docs/review\u0000.md' }, { file: `${'a'.repeat(253)}.md` },
  { text: 'x'.repeat(16 * 1024 + 1) }, { challenge_focus: 'x'.repeat(2048 + 1) }, { review_focus: 'x'.repeat(2048 + 1) },
]
for (const table of refused) {
  doc = clone(); doc.review_guidelines = table
  assert.throws(() => root.resolvePolicy(doc), root.PolicyError, `reader accepted ${JSON.stringify(table).slice(0, 60)}`)
}
// `[review]` stays a v1 marker: the table could not have taken that name.
doc = clone(); doc.review = { file: 'docs/review-guidelines.md' }
assert.equal(root.detectShape(doc).shape, 'mixed')
assert.equal(vendored.detectShape(doc).shape, 'mixed')
console.log('review_guidelines reader cases OK')
JS

# [session_defaults] (harmon-init#2290 / harmon-devkit#2511, #2524): the root
# reader fork and the vendored harmon-devkit >= v0.83.1 reader must resolve and
# refuse the exact same [session_defaults] inputs.
node --input-type=module <<'JS'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { parseToml } from './scripts/lib/toml-lite.mjs'
import * as root from './scripts/devflow-policy.mjs'
import * as vendored from './.claude/skills/dev-flow-support/assets/devflow-policy.mjs'
const base = parseToml(readFileSync('.devflow.toml', 'utf8'))
const clone = () => structuredClone(base)
const defaults = {
  dispatch_order: 'orchestrator-choice',
  refill_freed_slot: true,
  mid_session_additions: 'same-milestone',
  on_usage_limit: 'pause-until-reset',
  follow_up_filing: 'required-only',
  always_ask: ['scope-changes', 'cap-overrides'],
  lane_permission_prompts: 'single-approval-only',
  escalation_channel: 'push-notification',
  teardown_after_merge: { branches: true, worktrees: true, tabs: true },
  run_retro: true,
  status_board_cadence_minutes: 30,
  status_board_style: 'combined',
}
for (const reader of [root, vendored]) {
  assert.deepEqual(reader.resolvePolicy(clone()).session_defaults, defaults)
  assert.deepEqual(reader.resolveAbsentPolicy().session_defaults, defaults)
  let doc = clone(); delete doc.session_defaults
  assert.deepEqual(reader.resolvePolicy(doc).session_defaults, defaults)
  doc = clone(); doc.session_defaults = {}
  assert.deepEqual(reader.resolvePolicy(doc).session_defaults, defaults)
  doc = clone()
  doc.session_defaults = {
    dispatch_order: 'highest-impact',
    refill_freed_slot: false,
    always_ask: ['scope-changes', 'cap-overrides', 'family-fallback'],
    teardown_after_merge: { branches: false, worktrees: false },
    status_board_cadence_minutes: 15,
    status_board_style: 'cards-only',
  }
  assert.deepEqual(reader.resolvePolicy(doc).session_defaults, {
    ...defaults,
    dispatch_order: 'highest-impact',
    refill_freed_slot: false,
    always_ask: ['scope-changes', 'cap-overrides', 'family-fallback'],
    teardown_after_merge: { branches: false, worktrees: false, tabs: true },
    status_board_cadence_minutes: 15,
    status_board_style: 'cards-only',
  })
  const mergeBase = clone(); mergeBase.session_defaults.dispatch_order = 'largest'
  doc = clone(); doc.session_defaults.dispatch_order = 'smallest'
  assert.equal(reader.resolvePolicy(doc, { mergeBaseDoc: mergeBase }).session_defaults.dispatch_order, 'largest')
  const refused = [
    { surprise: true },
    { end_condition: 'slate-done' },
    { end_merge_ready_count: 2 },
    { end_wall_clock_minutes: 60 },
    { dispatch_order: 'random' },
    { refill_freed_slot: 'yes' },
    { mid_session_additions: 'always' },
    { on_usage_limit: 'ignore' },
    { follow_up_filing: 'never' },
    { always_ask: ['scope-changes'] },
    { always_ask: ['scope-changes', 'cap-overrides', 'scope-changes'] },
    { always_ask: ['scope-changes', 'cap-overrides', 'unknown'] },
    { lane_permission_prompts: 'auto-approve-all' },
    { escalation_channel: 'none' },
    { teardown_after_merge: { worktrees: false } },
    { teardown_after_merge: { branches: true, worktrees: false } },
    { teardown_after_merge: { extra: true } },
    { run_retro: 1 },
    { status_board_cadence_minutes: 0 },
    { status_board_cadence_minutes: 1441 },
    { status_board_cadence_minutes: 1.5 },
    { status_board_style: 'json' },
  ]
  for (const table of refused) {
    doc = clone(); doc.session_defaults = table
    assert.throws(() => reader.resolvePolicy(doc), reader.PolicyError, `reader accepted ${JSON.stringify(table)}`)
  }
}
console.log('session_defaults root and vendored reader parity cases OK')
JS

# Gate budget and concurrency keys (harmon-init#2291 / harmon-devkit#2502):
# the root reader fork and the vendored harmon-devkit >= v0.84.0 reader must
# resolve, override, disclose, and refuse the exact same inputs.
node --input-type=module <<'JS'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { parseToml } from './scripts/lib/toml-lite.mjs'
import * as root from './scripts/devflow-policy.mjs'
import * as vendored from './.claude/skills/dev-flow-support/assets/devflow-policy.mjs'
const base = parseToml(readFileSync('.devflow.toml', 'utf8'))
const clone = () => structuredClone(base)
assert.equal(root.FULL_GATE_RUNS_MIN, vendored.FULL_GATE_RUNS_MIN)
assert.equal(root.FULL_GATE_RUNS_MAX, vendored.FULL_GATE_RUNS_MAX)
assert.equal(root.MAX_CONCURRENT_FULL_GATES_MIN, vendored.MAX_CONCURRENT_FULL_GATES_MIN)
assert.equal(root.MAX_CONCURRENT_FULL_GATES_MAX, vendored.MAX_CONCURRENT_FULL_GATES_MAX)
for (const reader of [root, vendored]) {
  const defaultResolved = reader.resolvePolicy(clone())
  assert.equal(defaultResolved.rounds.full_gate_runs, null)
  assert.equal(defaultResolved.gates.max_concurrent_full_gates, null)
  const absentResolved = reader.resolveAbsentPolicy()
  assert.equal(absentResolved.rounds.full_gate_runs, null)
  assert.equal(absentResolved.gates.max_concurrent_full_gates, null)
  for (const val of [1, 100]) {
    const doc = clone()
    doc.rounds.standard.full_gate_runs = val
    doc.gates.max_concurrent_full_gates = val
    const res = reader.resolvePolicy(doc)
    assert.equal(res.rounds.full_gate_runs, val)
    assert.equal(res.gates.max_concurrent_full_gates, val)
  }
  const mergeBase = clone()
  mergeBase.rounds.standard.full_gate_runs = 2
  mergeBase.gates.max_concurrent_full_gates = 3
  const branch = clone()
  branch.rounds.standard.full_gate_runs = 50
  branch.gates.max_concurrent_full_gates = 50
  const mbRes = reader.resolvePolicy(branch, { mergeBaseDoc: mergeBase })
  assert.equal(mbRes.rounds.full_gate_runs, 2)
  assert.equal(mbRes.gates.max_concurrent_full_gates, 3)
  const overridden = reader.resolvePolicy(clone(), { fullGateRuns: 1, maxConcurrentFullGates: 2 })
  assert.equal(overridden.rounds.full_gate_runs, 1)
  assert.equal(overridden.gates.max_concurrent_full_gates, 2)
  assert.deepEqual(
    overridden.disclosures.filter((d) => d.code === 'gate-budget-override'),
    [
      { code: 'gate-budget-override', setting: 'full_gate_runs', value: '1', baseline: 'unbounded', source: 'operator' },
      { code: 'gate-budget-override', setting: 'max_concurrent_full_gates', value: '2', baseline: 'unbounded', source: 'operator' },
    ],
  )
  for (const bad of [0, -1, 101, 1.5, '1', true, null]) {
    let doc = clone()
    doc.rounds.standard.full_gate_runs = bad
    assert.throws(() => reader.resolvePolicy(doc), reader.PolicyError)
    doc = clone()
    doc.gates.max_concurrent_full_gates = bad
    assert.throws(() => reader.resolvePolicy(doc), reader.PolicyError)
    assert.throws(() => reader.resolvePolicy(clone(), { fullGateRuns: bad }), reader.PolicyError)
    assert.throws(() => reader.resolvePolicy(clone(), { maxConcurrentFullGates: bad }), reader.PolicyError)
  }
  const badRunGate = clone()
  badRunGate.run['standardize-repo'].gates = { max_concurrent_full_gates: 1 }
  assert.throws(() => reader.resolvePolicy(badRunGate), reader.PolicyError)
}
for (const scriptPath of ['scripts/devflow-policy.mjs', '.claude/skills/dev-flow-support/assets/devflow-policy.mjs']) {
  const textOut = execFileSync('node', [scriptPath, 'resolve', '--policy', '.devflow.toml', '--registry', 'agent-registry.json', '--taskfile-dir', '.'], { encoding: 'utf8' })
  assert.match(textOut, /full_gate_runs=unbounded/)
  assert.match(textOut, /max_concurrent_full_gates=unbounded/)
  const overrideOut = execFileSync('node', [scriptPath, 'resolve', '--policy', '.devflow.toml', '--registry', 'agent-registry.json', '--taskfile-dir', '.', '--full-gate-runs', '1', '--max-concurrent-full-gates', '2'], { encoding: 'utf8' })
  assert.match(overrideOut, /full_gate_runs=1/)
  assert.match(overrideOut, /max_concurrent_full_gates=2/)
  for (const flag of ['--full-gate-runs', '--max-concurrent-full-gates']) {
    for (const badArg of ['0', '101', '-1', '1.5', 'abc']) {
      let exitStatus = 0
      try {
        execFileSync('node', [scriptPath, 'resolve', '--policy', '.devflow.toml', flag, badArg], { stdio: 'pipe' })
      } catch (err) {
        exitStatus = err.status
      }
      assert.equal(exitStatus, 2, `${scriptPath} ${flag} ${badArg} must exit 2, got ${exitStatus}`)
    }
  }
}
console.log('gate-budget root and vendored reader parity cases OK')

// Only the root reader understands after_red_full_gate at this pin.
const ask = clone()
ask.gates.after_red_full_gate = 'ask'
const lighter = clone()
lighter.gates.after_red_full_gate = 'lighter-gate'
assert.equal(root.resolvePolicy(lighter, { mergeBaseDoc: ask }).gates.after_red_full_gate, 'ask')
assert.equal(root.resolvePolicy(ask, { mergeBaseDoc: lighter }).gates.after_red_full_gate, 'lighter-gate')
assert.ok(!Object.hasOwn(root.resolvePolicy(lighter, { mergeBaseDoc: base }).gates, 'after_red_full_gate'))
const badRun = structuredClone(ask)
badRun.run['standardize-repo'].gates = { after_red_full_gate: 'lighter-gate' }
assert.throws(() => root.resolvePolicy(badRun), /gates\.after_red_full_gate/)
for (const bad of ['skip', true, null, ['ask']]) {
  const doc = clone()
  doc.gates.after_red_full_gate = bad
  assert.throws(() => root.resolvePolicy(doc), root.PolicyError)
  assert.throws(() => root.resolvePolicy(base, { afterRedFullGate: bad }), root.PolicyError)
}
const resolve = (...args) => execFileSync('node', [
  'scripts/devflow-policy.mjs', 'resolve', '--policy', '.devflow.toml',
  '--registry', 'agent-registry.json', '--taskfile-dir', '.', ...args
], { encoding: 'utf8', stdio: 'pipe' })
assert.ok(!Object.hasOwn(JSON.parse(resolve('--json')).gates, 'after_red_full_gate'))
assert.doesNotMatch(resolve(), /after_red_full_gate/)
for (const value of ['ask', 'lighter-gate']) {
  const flag = ['--after-red-full-gate', value]
  assert.match(resolve(...flag), new RegExp('^gates\\[.* after_red_full_gate=' + value + '$', 'm'))
  const result = JSON.parse(resolve(...flag, '--json'))
  assert.equal(result.gates.after_red_full_gate, value)
  const baseline = value === 'ask' ? 'lighter-gate' : 'ask'
  const overridden = root.resolvePolicy(value === 'ask' ? lighter : ask, { afterRedFullGate: value })
  const disclosure = { code: 'gate-budget-override', setting: 'after_red_full_gate', value, baseline, source: 'operator' }
  assert.equal(overridden.gates.after_red_full_gate, value)
  assert.deepEqual(overridden.disclosures, [disclosure])
  assert.deepEqual(result.disclosures, value === 'ask' ? [] : [disclosure])
}
assert.throws(() => resolve('--after-red-full-gate', 'skip'), { status: 2 })
console.log('after_red_full_gate root reader cases OK')
JS

# Check the root CLI with the setting in the file and no operator override.
(
    policy_dir="$(mktemp -d "${TMPDIR:-/tmp}/after-red-full-gate.XXXXXX")"
    trap 'rm -rf "$policy_dir"' EXIT
    awk '{ print } $0 == "[gates]" { print "after_red_full_gate = \"lighter-gate\"" }' .devflow.toml >"$policy_dir/policy.toml"
    node scripts/devflow-policy.mjs resolve --policy "$policy_dir/policy.toml" \
        --registry agent-registry.json --taskfile-dir . --json |
        jq -e '.gates.after_red_full_gate == "lighter-gate"' >/dev/null
)

# Per-reviewer settings must resolve identically in the root and pinned readers.
node --input-type=module <<'JS'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { parseToml } from './scripts/lib/toml-lite.mjs'
import * as root from './scripts/devflow-policy.mjs'
import * as vendored from './.claude/skills/dev-flow-support/assets/devflow-policy.mjs'
import { createSchemaValidator } from './scripts/lib/json-schema-subset.mjs'
const base = parseToml(readFileSync('.devflow.toml', 'utf8'))
const fixture = structuredClone(base)
fixture.stage.integration = { finder: [
  { id: 'codex-cloud', trigger: 'fixture full', gates: true, carry: 'identity', completion: { kind: 'review', actor_id: 199175422 } },
  { id: 'coderabbit-cloud', trigger: 'fixture full', trigger_incremental: 'fixture incremental', budget: 3, rounds: { full: [1], incremental: [2, 3] }, gates: false, carry: 'identity-or-incremental' },
] }
const override = { run_id: 'finder-test', instruction: 'Operator requests one full review only', finders: [{ id: 'coderabbit-cloud', budget: 1, rounds: 1 }] }
for (const reader of [root, vendored]) {
  const result = reader.resolvePolicy(fixture)
  assert.deepEqual(result.stages.integration.finders, ['codex-cloud', 'coderabbit-cloud'])
  assert.deepEqual(result.stages.integration.finder, fixture.stage.integration.finder)
  const changed = reader.resolvePolicy(fixture, { runId: 'finder-test', finderOverrides: override })
  assert.equal(changed.stages.integration.finder[1].budget, 1)
  assert.equal(changed.stages.integration.finder[1].rounds, 1)
  assert.deepEqual(changed.finder_repository, fixture.stage.integration.finder)
  const validate = reader.validateFinderDisclosure ?? reader.validateResolvedPolicy
  validate(changed)
  const tampered = structuredClone(changed)
  tampered.stages.integration.finder[1].budget = 99
  assert.throws(() => validate(tampered), /disclose every difference/)
  assert.throws(() => reader.resolvePolicy(fixture, { runId: 'wrong', finderOverrides: override }), /run_id must match/)
  const candidate = structuredClone(fixture)
  candidate.stage.integration.finder[1].budget = 9
  assert.equal(reader.resolvePolicy(candidate, { mergeBaseDoc: fixture }).stages.integration.finder[1].budget, 3)
  for (const patch of [
    { budget: -1 }, { budget: 1.5 }, { gates: 'yes' }, { carry: 'maybe' },
    { trigger: '' }, { trigger_incremental: false }, { rounds: 0 },
    { rounds: { full: [1], incremental: [1] } }, { rounds: { typo: [1] } },
    { completion: { kind: 'review', actor_id: '123' } }, { typo: true },
    { completion: { kind: 'workflow', actor_id: 1, workflow: 'review' } },
    { completion: { kind: 'reaction', actor_id: 1, reaction: '+1', body: 'foreign' } },
  ]) {
    const invalid = structuredClone(fixture)
    Object.assign(invalid.stage.integration.finder[0], patch)
    assert.throws(() => reader.resolvePolicy(invalid))
  }
  const duplicate = structuredClone(fixture)
  duplicate.stage.integration.finder.push(structuredClone(duplicate.stage.integration.finder[0]))
  assert.throws(() => reader.resolvePolicy(duplicate), /duplicate finder IDs/)
}
assert.deepEqual(root.resolvePolicy(fixture).stages.integration, vendored.resolvePolicy(fixture).stages.integration)
// Schema accepts all completion kinds and rejects field/type mistakes.
const schema = JSON.parse(readFileSync('.devflow.schema.json', 'utf8'))
const finderSchema = { ...schema.$defs.integration_finder, $defs: Object.fromEntries(
  ['integration_finder', 'finder_rounds', 'finder_completion'].map(key => [key, schema.$defs[key]])
) }
const engine = createSchemaValidator(finderSchema)
engine.assertSupportedSchema(finderSchema)
for (const entry of base.stage.integration.finder) assert.deepEqual(engine.validate(entry, finderSchema, '$finder'), [])
for (const completion of [
  { kind: 'review', actor_id: 1 }, { kind: 'comment', actor_id: 1, body: 'complete' },
  { kind: 'reaction', actor_id: 1, reaction: '+1' },
  { kind: 'workflow', actor_id: 1, workflow: 'review.yml', conclusion: 'success' },
]) {
  const candidate = structuredClone(fixture)
  candidate.stage.integration.finder[0].completion = completion
  assert.deepEqual(engine.validate(candidate.stage.integration.finder[0], finderSchema, '$finder'), [])
}
for (const patch of [{ budget: -1 }, { rounds: {} }, { rounds: 0 },
  { completion: { kind: 'review', actor_id: '1' } }, { carry: 'unknown' },
  { completion: { kind: 'comment', actor_id: 1 } }, { unknown: true }]) {
  const candidate = structuredClone(fixture)
  Object.assign(candidate.stage.integration.finder[0], patch)
  assert.notEqual(engine.validate(candidate.stage.integration.finder[0], finderSchema, '$finder').length, 0)
}
console.log('root and vendored per-reviewer finder parity and schema cases OK')
JS

# The bottom-rung rename (ADR 2026-12-20). One ladder: the reader, the shared
# scripts/lib/tier-ladder.mjs the reconciler and registry helpers import, and
# the reader vendored at the skills pin must all state the same rungs and
# alias, and the role-tier enums of the brief, plan and result schemas must
# match their vendored copies. Then the reader's alias behaviour, library-level.
node --input-type=module <<'JS'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { parseToml } from './scripts/lib/toml-lite.mjs'
import * as reader from './scripts/devflow-policy.mjs'
import * as ladder from './scripts/lib/tier-ladder.mjs'
import * as vendored from './.claude/skills/dev-flow-support/assets/devflow-policy.mjs'
import { TIER_ORDER as registryRolesOrder } from './scripts/lib/registry-roles.mjs'
import { TIER_VALUES as reconcileValues } from './scripts/classification-reconcile.mjs'

for (const [name, other] of [['scripts/lib/tier-ladder.mjs', ladder.TIER_ORDER], ['scripts/lib/registry-roles.mjs', registryRolesOrder], ['the vendored reader', vendored.BUILTIN_TIER_ORDER]]) {
  assert.deepEqual([...other], [...reader.BUILTIN_TIER_ORDER], `${name} disagrees with the reader's ladder`)
}
assert.deepEqual([...ladder.LEGACY_TIER_ORDER], [...reader.LEGACY_TIER_ORDER], 'tier-ladder.mjs disagrees with the reader on the previous ladder')
assert.deepEqual([...vendored.LEGACY_TIER_ORDER], [...reader.LEGACY_TIER_ORDER], 'the vendored reader disagrees on the previous ladder')
assert.deepEqual([...ladder.BOTTOM_TIER_SPELLINGS], [...reader.BOTTOM_TIER_SPELLINGS], 'tier-ladder.mjs disagrees with the reader on the bottom-rung spellings')
assert.deepEqual([...reconcileValues].sort(), [...new Set([...reader.BUILTIN_TIER_ORDER, ...reader.LEGACY_TIER_ORDER])].sort(), 'classification-reconcile.mjs disagrees with the reader on the Tier label values')
for (const order of [reader.BUILTIN_TIER_ORDER, reader.LEGACY_TIER_ORDER, ['micro', 'local'], ['local', 'micro', 'economy', 'standard', 'frontier', 'apex'], []]) {
  assert.equal(ladder.isAcceptedTierOrder(order), reader.isAcceptedTierOrder(order), `isAcceptedTierOrder disagrees on [${order}]`)
  for (const value of ['micro', 'local', 'economy', 'apex', 'adaptive']) {
    assert.equal(ladder.canonicalTier(value, order), reader.canonicalTier(value, order), `canonicalTier disagrees on ${value} under [${order}]`)
  }
}

// Role-tier enums: ai/schemas/ (and their template twins) against the copies
// vendored at the skills pin, compared as data, not bytes (formatting differs).
const roleTierEnums = (doc) => {
  const found = []
  const walk = (node, path) => {
    if (Array.isArray(node)) return node.forEach((item, i) => walk(item, `${path}[${i}]`))
    if (!node || typeof node !== 'object') return
    if (Array.isArray(node.enum) && node.enum.includes('apex')) found.push([path, node.enum])
    for (const [key, value] of Object.entries(node)) walk(value, `${path}.${key}`)
  }
  walk(doc, '$')
  return found
}
for (const name of ['brief.envelope', 'plan', 'result', 'result.envelope']) {
  const vendoredEnums = roleTierEnums(JSON.parse(readFileSync(`.claude/skills/dev-flow-support/assets/schemas/${name}.schema.json`, 'utf8')))
  assert.ok(vendoredEnums.length > 0, `${name}: no role-tier enum found in the vendored copy`)
  for (const file of [`ai/schemas/${name}.schema.json`, `template/ai/schemas/${name}.schema.json`]) {
    const enums = roleTierEnums(JSON.parse(readFileSync(file, 'utf8')))
    assert.deepEqual(enums, vendoredEnums, `${file}: role-tier enums differ from the vendored copy`)
    for (const [path, values] of enums) {
      assert.ok(values.includes('micro') && values.includes('local'), `${file} ${path} must accept micro and the deprecated local`)
    }
  }
}

// The shipped registries rename the rung, and no model changes rung: the two
// models that were `local` are now `micro`, and nothing is spelled `local`.
for (const file of ['agent-registry.json']) {
  const doc = JSON.parse(readFileSync(file, 'utf8'))
  const atBottom = doc.families.flatMap((f) => (f.models ?? []).filter((m) => ['micro', 'local'].includes(m.tier)).map((m) => `${f.slug}/${m.slug}:${m.tier}`)).sort()
  assert.deepEqual(atBottom, ['meta/muse-glimmer:micro', 'qwen/coder-30b:micro'], `${file}: bottom-rung models`)
}
assert.ok(!/"tier": "local"/.test(readFileSync('template/agent-registry.json.jinja', 'utf8')), 'template/agent-registry.json.jinja still spells a model tier local')

// Reader alias behaviour.
const base = parseToml(readFileSync('.devflow.toml', 'utf8'))
assert.deepEqual(base.tier_order, ['micro', 'economy', 'standard', 'frontier', 'apex'])
const codes = (result, code) => (result.warnings ?? []).filter((w) => w.code === code).map((w) => w.subject)
// The canonical ladder resolves with no diagnostic about the tier name.
let result = reader.resolvePolicy(structuredClone(base), { issueTier: { risk: 'trivial', complexity: 'xs' } })
assert.deepEqual(codes(result, 'tier-alias'), [])
assert.equal(result.issue_tier.tier, 'micro')
// The previous ladder still resolves, in its own spelling and with no alias warning.
const legacy = structuredClone(base)
legacy.tier_order = [...reader.LEGACY_TIER_ORDER]
for (const row of Object.values(legacy.tier.matrix)) for (const [risk, cell] of Object.entries(row)) if (cell === 'micro') row[risk] = 'local'
result = reader.resolvePolicy(structuredClone(legacy), { issueTier: { risk: 'trivial', complexity: 'xs' } })
assert.deepEqual(codes(result, 'tier-alias'), [])
assert.equal(result.issue_tier.tier, 'local')
assert.deepEqual(result.tier_order, [...reader.LEGACY_TIER_ORDER])
// A mixed ladder, or either spelling off the bottom, is refused naming the canonical ladder.
for (const order of [['micro', 'local', 'economy', 'standard', 'frontier', 'apex'], ['local', 'micro', 'economy', 'standard', 'frontier', 'apex'], ['economy', 'micro', 'standard', 'frontier', 'apex'], ['economy', 'standard', 'frontier', 'apex', 'local']]) {
  const doc = structuredClone(base)
  doc.tier_order = order
  assert.throws(() => reader.resolvePolicy(doc), (err) => err.message.includes('[micro, economy, standard, frontier, apex]'), `[${order}] was not refused naming the canonical ladder`)
}
// Each alias input resolves as micro with a tier-alias warning, never unknown.
let doc = structuredClone(base)
doc.role.implementer.tier = 'local'
doc.rigor.standard.implementer_tier = 'local'
doc.rigor.standard.orchestrator_tier = 'local'
doc.rigor.standard.challenger_tier = 'local'
doc.rigor.standard.reviewer_tier = 'local'
doc.rigor.standard.integrator_tier = 'local'
result = reader.resolvePolicy(doc)
assert.equal(result.roles.implementer.tier, 'micro')
assert.ok(codes(result, 'tier-alias').includes('role.implementer'))
doc = structuredClone(base)
doc.tier.matrix.m.trivial = 'local'
result = reader.resolvePolicy(doc, { issueTier: { risk: 'trivial', complexity: 'm' } })
assert.equal(result.tier_matrix.m.trivial, 'micro')
assert.equal(result.issue_tier.tier, 'micro')
assert.deepEqual(codes(result, 'tier-alias'), ['tier.matrix.m.trivial'])
result = reader.resolvePolicy(structuredClone(base), { issueTier: { risk: 'trivial', complexity: 'xs', tier: 'local' } })
assert.equal(result.issue_tier.stored_tier, 'micro')
assert.equal(result.issue_tier.cache, 'match')
assert.deepEqual(codes(result, 'tier-alias'), ['issue.tier'])
result = reader.resolvePolicy(structuredClone(base), { tierLabels: { reviewer: 'local' } })
assert.equal(result.roles.reviewer.tier, 'micro')
assert.equal(result.roles.reviewer.source, 'label')
assert.deepEqual(codes(result, 'tier-alias'), ['tier:reviewer'])
assert.deepEqual(codes(result, 'tier-unknown'), [])
result = reader.resolvePolicy(structuredClone(base), { pinnedTier: { tier: 'local', markerTrusted: true, valueTrusted: true } })
assert.equal(result.pin.status, 'honored')
assert.equal(result.pin.tier, 'micro')
assert.deepEqual(codes(result, 'tier-alias'), ['pin'])
// A registry model tier in the other spelling serves the rung and is named.
const registry = JSON.parse(readFileSync('agent-registry.json', 'utf8'))
const resolved = reader.resolvePolicy(structuredClone(base))
assert.deepEqual(reader.registryTierAliasWarnings(resolved, registry), [])
const aliasRegistry = structuredClone(registry)
const micro = aliasRegistry.families.flatMap((f) => (f.models ?? []).map((m) => [f, m])).filter(([, m]) => m.tier === 'micro')
assert.ok(micro.length > 0, 'the registry has no micro model to alias')
for (const [, m] of micro) m.tier = 'local'
assert.deepEqual(reader.registryTierAliasWarnings(resolved, aliasRegistry).map((w) => w.code), micro.map(() => 'tier-alias'))
assert.deepEqual(reader.registryTierAliasWarnings(reader.resolvePolicy(structuredClone(legacy)), aliasRegistry), [])
console.log('tier ladder: one definition, vendored schema enums and reader alias cases OK')
JS
