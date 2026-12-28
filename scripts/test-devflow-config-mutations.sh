#!/usr/bin/env bash
# Negative controls for the v2 policy validator.
set -euo pipefail

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cp -R . "$tmp/repo"
cd "$tmp/repo"
cp .devflow.toml "$tmp/pristine.devflow.toml"

reset_policy() {
    cp "$tmp/pristine.devflow.toml" .devflow.toml
}

replace_once() {
    python3 - "$1" "$2" <<'PY'
import pathlib
import sys

path = pathlib.Path(".devflow.toml")
text = path.read_text()
old, new = sys.argv[1:]
if text.count(old) != 1:
    raise SystemExit(f"expected exactly one occurrence of {old!r}, found {text.count(old)}")
path.write_text(text.replace(old, new, 1))
PY
}

replace_in_table() {
    python3 - "$1" "$2" "$3" <<'PY'
import pathlib
import sys

path = pathlib.Path(".devflow.toml")
table, old, new = sys.argv[1:]
text = path.read_text()
marker = f"[{table}]"
start = text.index(f"\n{marker}\n") + 1
end = text.find("\n[", start + len(marker))
if end == -1:
    end = len(text)
section = text[start:end]
if section.count(old) != 1:
    raise SystemExit(
        f"expected exactly one occurrence of {old!r} in {marker}, found {section.count(old)}"
    )
path.write_text(text[:start] + section.replace(old, new, 1) + text[end:])
PY
}

append_text() {
    python3 - "$1" <<'PY'
import pathlib
import sys

path = pathlib.Path(".devflow.toml")
path.write_text(path.read_text() + sys.argv[1])
PY
}

delete_table() {
    python3 - "$1" <<'PY'
import pathlib
import sys

path = pathlib.Path(".devflow.toml")
text = path.read_text()
marker = f"[{sys.argv[1]}]"
start = text.index(f"\n{marker}\n") + 1
end = text.find("\n[", start + len(marker))
if end == -1:
    path.write_text(text[:start])
else:
    path.write_text(text[:start] + text[end + 1 :])
PY
}

rejects() {
    name="$1"
    shift
    "$@"
    if ./scripts/test-devflow-config.sh >/dev/null 2>&1; then
        echo "FAIL: accepted mutation: $name" >&2
        exit 1
    fi
    reset_policy
}

rejects legacy-version replace_once 'schema_version = 2' 'schema_version = 1'
rejects unknown-gate replace_in_table gates 'round_code      = "verify"' 'round_code      = "bad gate"'
rejects retired-tier-table append_text $'\n[tier.standard]\n'
rejects unknown-harness replace_in_table role.implementer '"codex-cli"' '"unknown-harness"'
rejects misspelled-tier-escalation replace_in_table rigor.cursory tier_escalation tier_escaltion
rejects wrong-stage-finder replace_in_table stage.challenge 'finders = ["codex-adversarial"]' 'finders = ["codex-verification"]'
rejects stage-pool-role-mismatch replace_in_table stage.integration '[stage.integration]' $'[stage.integration]\npool = ["codex-cli"]'
rejects extra-stage-table append_text $'\n[stage.integraton]\n'
# harmon-init#1571: review_trigger is a closed three-value scalar on
# [stage.integration] alone, and the shipped value is after-ci.
rejects unknown-review-trigger replace_in_table stage.integration 'review_trigger = "after-ci"' 'review_trigger = "parallel"'
rejects non-string-review-trigger replace_in_table stage.integration 'review_trigger = "after-ci"' 'review_trigger = ["with-push"]'
rejects review-trigger-outside-integration replace_in_table stage.review '[stage.review]' $'[stage.review]\nreview_trigger = "after-ci"'
rejects non-default-shipped-review-trigger replace_in_table stage.integration 'review_trigger = "after-ci"' 'review_trigger = "with-push"'
rejects invalid-strategy-topology replace_in_table strategy.oneshot 'topology    = "single-agent"' 'topology    = "nonsense"'
rejects invalid-strategy-planning replace_in_table strategy.oneshot 'planning    = "inline"' 'planning    = "nonsense"'
rejects invalid-strategy-delegation replace_in_table strategy.oneshot 'delegation  = "none"' 'delegation  = "nonsense"'
rejects unknown-strategy-key replace_in_table strategy.oneshot '[strategy.oneshot]' $'[strategy.oneshot]\nsurprise = true'
rejects constitutional-strategy-gate replace_in_table strategy.oneshot 'human_gates = []' 'human_gates = ["merge"]'
rejects inverted-role-tier replace_in_table rigor.cursory 'implementer_tier  = "economy"' 'implementer_tier  = "apex"'
rejects adaptive-role-tier replace_in_table rigor.standard 'reviewer_tier     = "standard"' 'reviewer_tier     = "adaptive"'
# [tier.matrix] (ADR 2026-09-30 D4): a closed 5 x 5 grid of tier_order rungs.
rejects adaptive-matrix-cell replace_in_table tier.matrix 'xs = { trivial = "micro"' 'xs = { trivial = "adaptive"'
rejects unknown-matrix-cell replace_in_table tier.matrix 'xs = { trivial = "micro"' 'xs = { trivial = "ultra"'
rejects missing-matrix-column replace_in_table tier.matrix 'xl = { trivial = "frontier", ' 'xl = { '
rejects extra-matrix-column replace_in_table tier.matrix 'xs = { trivial' 'xs = { extreme = "apex", trivial'
rejects unknown-matrix-row replace_in_table tier.matrix 'xl = {' 'xxl = {'
rejects tier-table-without-matrix replace_once $'\n[tier.matrix]\n' $'\n[tier.grid]\n'
# [review_guidelines] (harmon-init#1530): a closed table whose file/text are
# mutually exclusive and whose file is a safe repo-relative path. The reader
# unit cases in test-devflow-config.sh cover the full refusal list; these
# prove the SHIPPED file's validation path refuses them end to end.
rejects review-guidelines-unknown-key replace_in_table review_guidelines 'review_focus    = ""' $'review_focus    = ""\nsurprise = true'
rejects review-guidelines-both-sources replace_in_table review_guidelines 'review_focus    = ""' $'review_focus    = ""\ntext = "inline"'
rejects review-guidelines-dotdot-path replace_in_table review_guidelines 'file            = "docs/review-guidelines.md"' 'file            = "../docs/review-guidelines.md"'
rejects review-table-is-v1-marker replace_once $'\n[review_guidelines]\n' $'\n[review]\n'
# [session_defaults] (harmon-init#2290): closed optional table with bounded
# enums, integer cadence, mandatory always_ask approvals, and cross-field
# teardown validation.
rejects session-defaults-unknown-key replace_in_table session_defaults 'status_board_style           = "combined"' $'status_board_style           = "combined"\nsurprise = true'
rejects session-defaults-retired-end-condition replace_in_table session_defaults 'status_board_style           = "combined"' $'status_board_style           = "combined"\nend_condition = "slate-done"'
rejects session-defaults-cadence-zero replace_in_table session_defaults 'status_board_cadence_minutes = 30' 'status_board_cadence_minutes = 0'
rejects session-defaults-cadence-too-large replace_in_table session_defaults 'status_board_cadence_minutes = 30' 'status_board_cadence_minutes = 1441'
rejects session-defaults-always-ask-drops-mandatory replace_in_table session_defaults 'always_ask                   = ["scope-changes", "cap-overrides"]   # (all-of)' 'always_ask                   = ["scope-changes"]'
rejects session-defaults-teardown-invalid-pairing replace_in_table session_defaults 'teardown_after_merge         = { branches = true, worktrees = true, tabs = true }' 'teardown_after_merge         = { branches = true, worktrees = false, tabs = true }'
# Gate budget and concurrency keys (harmon-init#2291): optional bounded integers
# 1..100 on [rounds.*].full_gate_runs and [gates].max_concurrent_full_gates.
rejects full-gate-runs-zero replace_in_table rounds.standard 'wall_clock_min = 720' $'wall_clock_min = 720\nfull_gate_runs = 0'
rejects full-gate-runs-too-large replace_in_table rounds.standard 'wall_clock_min = 720' $'wall_clock_min = 720\nfull_gate_runs = 101'
rejects full-gate-runs-fractional replace_in_table rounds.standard 'wall_clock_min = 720' $'wall_clock_min = 720\nfull_gate_runs = 1.5'
rejects max-concurrent-full-gates-zero replace_in_table gates 'round_code      = "verify"' $'round_code      = "verify"\nmax_concurrent_full_gates = 0'
rejects max-concurrent-full-gates-too-large replace_in_table gates 'round_code      = "verify"' $'round_code      = "verify"\nmax_concurrent_full_gates = 101'
rejects max-concurrent-full-gates-string replace_in_table gates 'round_code      = "verify"' $'round_code      = "verify"\nmax_concurrent_full_gates = "1"'
rejects after-red-full-gate-unknown replace_in_table gates '[gates]' $'[gates]\nafter_red_full_gate = "skip"'
rejects after-red-full-gate-boolean replace_in_table gates '[gates]' $'[gates]\nafter_red_full_gate = true'

# Exercise the shipped JS parser directly. Python's tomllib also rejects
# these mutations in test-devflow-config.sh, but that would let a regression
# in toml-lite.mjs hide behind the reference parser instead of proving both
# readers enforce the same numeric grammar.
for malformed in 1e 1__2 1_; do
    reset_policy
    replace_in_table rounds.standard 'challenge      = 3' "challenge      = $malformed"
    if node scripts/devflow-policy.mjs resolve --policy .devflow.toml >/dev/null 2>&1; then
        echo "FAIL: JS reader accepted malformed number: $malformed" >&2
        exit 1
    fi
done

resolve_reader() {
    node scripts/devflow-policy.mjs resolve \
        --policy .devflow.toml \
        --registry agent-registry.json \
        --taskfile-dir . \
        "$@" >/dev/null
}

rejects_reader() {
    name="$1"
    shift
    reset_policy
    "$@"
    if resolve_reader 2>/dev/null; then
        echo "FAIL: JS reader accepted catalog mutation: $name" >&2
        exit 1
    fi
}

# The executable reader must enforce the same closed catalog as the schema,
# including dormant entries that this particular resolution does not select.
rejects_reader unknown-top-level-key replace_once 'schema_version = 2' $'schema_version = 2\nsurprise = true'
rejects_reader extra-stage-table append_text $'\n[stage.deploy]\n'
rejects_reader unknown-stage-key replace_in_table stage.challenge '[stage.challenge]' $'[stage.challenge]\nsurprise = []'
rejects_reader duplicate-fallback-finder replace_in_table stage.challenge \
    '# finder_fallbacks = []' \
    'finder_fallbacks = ["codex-verification", "codex-verification"]'
rejects_reader duplicate-stage-pool-harness replace_in_table stage.review \
    '[stage.review]' \
    $'[stage.review]\npool = ["codex-cli", "codex-cli"]'
rejects_reader unknown-review-trigger replace_in_table stage.integration \
    'review_trigger = "after-ci"' \
    'review_trigger = "parallel"'
rejects_reader non-string-review-trigger replace_in_table stage.integration \
    'review_trigger = "after-ci"' \
    'review_trigger = ["with-push"]'
rejects_reader review-trigger-outside-integration replace_in_table stage.review \
    '[stage.review]' \
    $'[stage.review]\nreview_trigger = "after-ci"'
rejects_reader empty-expected-activity append_text $'\n[stage.integration.expected_activity]\n'
rejects_reader pattern-notice append_text \
    $'\n[stage.integration.expected_activity]\nnotices = [{ actor_id = 424242, surface = "comment", pattern = ".*" }]\n'
rejects_reader workflow-outside-directory append_text \
    $'\n[stage.integration.expected_activity]\nworkflows = [".github/workflows/../elsewhere.yml"]\n'
rejects_reader non-string-default-strategy replace_once \
    'default_strategy = "plan"' \
    'default_strategy = 1'
rejects_reader missing-dormant-rigor delete_table rigor.light
rejects_reader adaptive-matrix-cell replace_in_table tier.matrix 'xs = { trivial = "micro"' 'xs = { trivial = "adaptive"'
rejects_reader unknown-matrix-cell replace_in_table tier.matrix 'xs = { trivial = "micro"' 'xs = { trivial = "ultra"'
rejects_reader missing-matrix-column replace_in_table tier.matrix 'xl = { trivial = "frontier", ' 'xl = { '
rejects_reader extra-matrix-column replace_in_table tier.matrix 'xs = { trivial' 'xs = { extreme = "apex", trivial'
rejects_reader unknown-matrix-row replace_in_table tier.matrix 'xl = {' 'xxl = {'
rejects_reader tier-table-without-matrix replace_once $'\n[tier.matrix]\n' $'\n[tier.grid]\n'
rejects_reader session-defaults-unknown-key replace_in_table session_defaults 'status_board_style           = "combined"' $'status_board_style           = "combined"\nsurprise = true'
rejects_reader session-defaults-retired-end-condition replace_in_table session_defaults 'status_board_style           = "combined"' $'status_board_style           = "combined"\nend_condition = "slate-done"'
rejects_reader session-defaults-retired-merge-ready-count replace_in_table session_defaults 'status_board_style           = "combined"' $'status_board_style           = "combined"\nend_merge_ready_count = 2'
rejects_reader session-defaults-retired-wall-clock replace_in_table session_defaults 'status_board_style           = "combined"' $'status_board_style           = "combined"\nend_wall_clock_minutes = 60'
rejects_reader session-defaults-cadence-zero replace_in_table session_defaults 'status_board_cadence_minutes = 30' 'status_board_cadence_minutes = 0'
rejects_reader session-defaults-cadence-too-large replace_in_table session_defaults 'status_board_cadence_minutes = 30' 'status_board_cadence_minutes = 1441'
rejects_reader session-defaults-cadence-fractional replace_in_table session_defaults 'status_board_cadence_minutes = 30' 'status_board_cadence_minutes = 1.5'
rejects_reader session-defaults-always-ask-drops-mandatory replace_in_table session_defaults 'always_ask                   = ["scope-changes", "cap-overrides"]   # (all-of)' 'always_ask                   = ["scope-changes"]'
rejects_reader session-defaults-teardown-branches-without-worktrees replace_in_table session_defaults 'teardown_after_merge         = { branches = true, worktrees = true, tabs = true }' 'teardown_after_merge         = { branches = true, worktrees = false, tabs = true }'
rejects_reader session-defaults-teardown-default-branches-without-worktrees replace_in_table session_defaults 'teardown_after_merge         = { branches = true, worktrees = true, tabs = true }' 'teardown_after_merge         = { worktrees = false }'
rejects_reader full-gate-runs-zero replace_in_table rounds.standard 'wall_clock_min = 720' $'wall_clock_min = 720\nfull_gate_runs = 0'
rejects_reader full-gate-runs-too-large replace_in_table rounds.standard 'wall_clock_min = 720' $'wall_clock_min = 720\nfull_gate_runs = 101'
rejects_reader full-gate-runs-dormant-invalid replace_in_table rounds.light 'wall_clock_min = 360' $'wall_clock_min = 360\nfull_gate_runs = 0'
rejects_reader max-concurrent-full-gates-zero replace_in_table gates 'round_code      = "verify"' $'round_code      = "verify"\nmax_concurrent_full_gates = 0'
rejects_reader max-concurrent-full-gates-too-large replace_in_table gates 'round_code      = "verify"' $'round_code      = "verify"\nmax_concurrent_full_gates = 101'
rejects_reader max-concurrent-full-gates-string replace_in_table gates 'round_code      = "verify"' $'round_code      = "verify"\nmax_concurrent_full_gates = "1"'
rejects_reader after-red-full-gate-unknown replace_in_table gates '[gates]' $'[gates]\nafter_red_full_gate = "skip"'
rejects_reader after-red-full-gate-boolean replace_in_table gates '[gates]' $'[gates]\nafter_red_full_gate = true'

# [session_defaults] is optional: deleting the table resolves cleanly to the
# documented defaults.
reset_policy
delete_table session_defaults
resolve_reader

# The matrix is optional: a policy without it is valid, and only an issue
# that carries a classification finds its derived-Tier rung indeterminate
# (exit 3) — never a guessed Tier, never a silent pass.
reset_policy
delete_table tier.matrix
resolve_reader
set +e
resolve_reader --risk high --complexity m 2>/dev/null
matrixless_status=$?
set -e
if [ "$matrixless_status" -ne 3 ]; then
    echo "FAIL: a classified issue under a matrix-less policy must be indeterminate (exit 3), got $matrixless_status" >&2
    exit 1
fi
rejects_reader unknown-rigor-order-entry replace_once \
    'rigor_order = ["cursory", "light", "standard", "thorough", "deep", "forensic"]' \
    'rigor_order = ["cursory", "ghost", "standard", "thorough", "deep", "forensic"]'

reset_policy
replace_in_table rigor.standard \
    'breadth           = "standard"' \
    $'breadth           = "standard"\nspend             = "standard"'
append_text $'\n[spend.standard]\nmax_tokens = 1000\nmax_usd = 1.5\n'
spend_resolved="$(node scripts/devflow-policy.mjs resolve \
    --policy .devflow.toml \
    --registry agent-registry.json \
    --taskfile-dir . \
    --json)"
if [ "$(printf '%s' "$spend_resolved" | jq -r '.spend.policy')" != "standard" ]; then
    echo "FAIL: JS reader did not resolve an optional per-rigor spend policy" >&2
    exit 1
fi

# Reader-specific semantic controls. These bypass the Python structural gate
# so each failure proves the shipped JavaScript reader enforces the contract.
reset_policy
replace_once 'default_strategy = "plan"' 'default_strategy = "ghost"'
if resolve_reader --strategy plan 2>/dev/null; then
    echo "FAIL: JS reader accepted a default_strategy outside the configured strategy family" >&2
    exit 1
fi

reset_policy
replace_in_table rounds.light 'challenge      = 2' 'challenge      = "oops"'
if resolve_reader 2>/dev/null; then
    echo "FAIL: JS reader accepted malformed inactive rounds policy" >&2
    exit 1
fi

reset_policy
replace_in_table rounds.standard 'wall_clock_min = 720' 'wall_clock_min = 0'
if resolve_reader 2>/dev/null; then
    echo "FAIL: JS reader accepted zero wall-clock ceiling" >&2
    exit 1
fi

reset_policy
replace_in_table role.implementer 'families  = ["claude", "gpt", "gemini"]' 'families  = ["claude"]'
if resolve_reader --strategy council 2>/dev/null; then
    echo "FAIL: JS reader counted council families outside implementer eligibility" >&2
    exit 1
fi

reset_policy
replace_in_table stage.review \
    '[stage.review]' \
    $'[stage.review]\npool = ["claude-code"]'
replace_in_table role.reviewer \
    'families  = ["gpt", "claude", "gemini"]    # (preference)' \
    'families  = ["gpt"]'
replace_in_table role.reviewer \
    'harnesses = ["codex-cli", "claude-code"]  # (preference) — same' \
    'harnesses = ["codex-cli"]'
if resolve_reader 2>/dev/null; then
    echo "FAIL: JS reader accepted a stage pool with no executable role-routing intersection" >&2
    exit 1
fi

# Omitting a role harness preference widens selection to every compatible
# registered harness. It must not skip executable-tuple validation: no
# reviewer-capable harness in this registry can execute the MAI family.
reset_policy
replace_in_table role.reviewer \
    'families  = ["gpt", "claude", "gemini"]    # (preference)' \
    'families  = ["mai"]'
replace_in_table role.reviewer \
    'harnesses = ["codex-cli", "claude-code"]  # (preference) — same' \
    '# harness preference intentionally omitted; every compatible harness is eligible'
if resolve_reader 2>/dev/null; then
    echo "FAIL: JS reader skipped executable-tuple validation for an unrestricted role" >&2
    exit 1
fi

bad_finder_registry="$tmp/bad-finder-registry.json"
jq '(.finders[] | select(.slug == "codex-adversarial").invocation.target) = "missing:target"' \
    agent-registry.json >"$bad_finder_registry"
reset_policy
if node scripts/devflow-policy.mjs resolve \
    --policy .devflow.toml \
    --registry "$bad_finder_registry" \
    --taskfile-dir . >/dev/null 2>&1; then
    echo "FAIL: JS reader accepted a local finder with a missing Taskfile target" >&2
    exit 1
fi

reset_policy
resolve_reader --rigor cursory --strategy oneshot
if resolve_reader --breadth "" 2>/dev/null; then
    echo "FAIL: JS reader accepted an empty breadth selection" >&2
    exit 1
fi

resolved="$(node scripts/devflow-policy.mjs resolve \
    --policy=.devflow.toml \
    --registry=agent-registry.json \
    --taskfile-dir=. \
    --rigor=forensic \
    --strategy=oneshot \
    --json)"
if [ "$(printf '%s' "$resolved" | jq -r '.rigor.level')" != "forensic" ]; then
    echo "FAIL: JS reader did not honor --key=value options" >&2
    exit 1
fi
if resolve_reader --rigro forensic 2>unknown-option.err; then
    echo "FAIL: JS reader accepted an unknown option" >&2
    exit 1
fi
grep -q 'unsupported option' unknown-option.err || {
    echo "FAIL: unknown option did not produce an explicit diagnostic" >&2
    exit 1
}

reset_policy
replace_in_table role.implementer \
    'harnesses = ["claude-code", "codex-cli", "antigravity"]' \
    'harnesses = "not-an-array"'
if resolve_reader 2>/dev/null; then
    echo "FAIL: JS reader accepted a non-array role harness preference" >&2
    exit 1
fi

reset_policy
replace_in_table role.reviewer \
    'harnesses = ["codex-cli", "claude-code"]  # (preference) — same' \
    '# harness preference intentionally omitted; every compatible harness is eligible'
replace_in_table stage.review \
    '[stage.review]' \
    $'[stage.review]\npool = ["codex-cli"]'
resolve_reader

reset_policy
replace_in_table strategy.human-led 'delegation  = "optional"' 'delegation  = "none"'
resolve_reader --strategy human-led

reset_policy
replace_in_table role.implementer '[role.implementer]' $'[role.implementer]\nharneses = ["codex-cli"]'
if resolve_reader 2>/dev/null; then
    echo "FAIL: JS reader accepted an unknown role preference key" >&2
    exit 1
fi

reset_policy
replace_in_table strategy.orchestrate 'delegation   = "required"' 'delegation   = "none"'
if resolve_reader --strategy orchestrate 2>/dev/null; then
    echo "FAIL: JS reader accepted lead-and-workers with delegation=none" >&2
    exit 1
fi

reset_policy
replace_once '[strategy.council]' '[strategy.panel]'
replace_in_table role.implementer 'families  = ["claude", "gpt", "gemini"]' 'families  = ["claude"]'
if resolve_reader --strategy panel 2>/dev/null; then
    echo "FAIL: JS reader let a renamed independent-proposals strategy bypass distinct-family validation" >&2
    exit 1
fi

reset_policy
append_text '
[rigor.standard.convergence]
converged = { all = [
  { predicate = "no_gating_findings" },
  { predicate = "repeat_after_fix" },
] }
'
resolve_reader

reset_policy
replace_in_table convergence \
    'converged = { all = [ { predicate = "no_gating_findings" } ] }' \
    'converged = { all = [ { predicate = "no_gating_findings" } ], extra_condition = true }'
if resolve_reader 2>/dev/null; then
    echo "FAIL: JS reader accepted an unknown convergence composition key" >&2
    exit 1
fi

reset_policy
replace_in_table convergence \
    'converged = { all = [ { predicate = "no_gating_findings" } ] }' \
    'converged = { all = [ { predicate = "no_gating_findings" }, { any = [ { predicate = "provenance_share", min = 0.5 }, { predicate = "repeat_after_fix" } ] } ] }'
append_text '
[rigor.standard.convergence]
converged = { all = [ { predicate = "no_gating_findings" }, { any = [ { min = 0.5, predicate = "provenance_share" }, { predicate = "repeat_after_fix" } ] } ] }
'
resolve_reader

reset_policy
replace_in_table convergence \
    'exclude_classes = ["design"]' \
    'exclude_classes = ["design", "design"]'
if resolve_reader 2>/dev/null; then
    echo "FAIL: JS reader accepted duplicate convergence exclude_classes" >&2
    exit 1
fi

reset_policy
if resolve_reader --closure /tmp/not-a-trust-boundary 2>closure.err; then
    echo "FAIL: JS reader accepted retired in-module --closure delegation" >&2
    exit 1
fi
grep -q 'cannot establish reader trust' closure.err || {
    echo "FAIL: --closure refusal did not explain the external trust boundary" >&2
    exit 1
}

task_targets="$tmp/task-targets.json"
task --list --json >"$task_targets"
node scripts/devflow-policy.mjs resolve \
    --policy .devflow.toml \
    --registry agent-registry.json \
    --task-targets "$task_targets" >/dev/null

# A requested selection belongs to the governing merge-base catalog. The
# candidate v2 catalog is still validated in full, but through its own defaults
# so a renamed v1-only rigor/strategy cannot be rejected by branch vocabulary
# before the trusted policy is decoded. Directly compatible v1 budget,
# strategy, and three-role tier values must survive that decode.
historical_policy="$tmp/historical-v1.toml"
cat >"$historical_policy" <<'TOML'
schema_version = 1
default_rigor = "standard"
default_strategy = "plan"
rigor_order = ["trivial", "standard"]

[rigor.trivial]
review = "driveby"
orchestrator_tier = "local"
implementer_tier = "local"
reviewer_tier = "economy"
budget = "bounded"

[rigor.standard]
review = "standard"
orchestrator_tier = "frontier"
implementer_tier = "standard"
reviewer_tier = "frontier"
budget = "bounded"

[review.driveby]
challenge = 1
review = 1
shepherd = 1
min_rounds = 1

[review.standard]
challenge = 3
review = 3
shepherd = 4
min_rounds = 1

[budget.bounded]
max_agent_runs = 7
max_parallel_agents = 2
wall_clock_min = 77
allow_tier_escalation = true

[strategy.plan]
topology = "single-agent"
planning = "explicit"
delegation = "optional"
human_gates = []
description = "Historical plan"

[strategy.legacy-council]
topology = "independent-proposals"
planning = "independent"
delegation = "required"
selection = "judge"
synthesis = true
min_agents = 2
human_gates = []
description = "Historical council"
TOML
historical_resolved="$(node scripts/devflow-policy.mjs resolve \
    --policy .devflow.toml \
    --merge-base-policy "$historical_policy" \
    --merge-base-registry agent-registry.json \
    --taskfile-dir . \
    --rigor trivial \
    --strategy legacy-council \
    --json)"
# harmon-init#1326: a historical policy has no base-merge exemption, so the
# decode may not invent one. v1/legacy spend integration and remediation from
# ONE shared total; an exempt ceiling on top would let a branch buy cycles the
# merge-base policy never permitted, which is exactly what the merge-base rule
# exists to prevent.
printf '%s' "$historical_resolved" | jq -e '
    .source == "merge-base-historical-decode:v1" and
    (.stages.integration | has("expected_activity") | not) and
    .rigor.level == "trivial" and
    .rigor.tier_escalation == true and
    .rounds.wall_clock_min == 77 and
    .rounds.integration_exempt == 0 and
    (.rounds | has("full_gate_runs")) and .rounds.full_gate_runs == null and
    (.gates | has("max_concurrent_full_gates")) and .gates.max_concurrent_full_gates == null and
    .breadth == {policy:"v1:bounded", max_agent_runs:7, max_parallel_agents:2} and
    .roles.orchestrator.tier == "local" and
    .roles.implementer.tier == "local" and
    .roles.reviewer.tier == "economy" and
    .roles.challenger.tier == "economy" and
    .strategy.name == "legacy-council" and
    .strategy.topology == "independent-proposals"
' >/dev/null || {
    echo "FAIL: JS reader did not preserve compatible merge-base v1 values" >&2
    exit 1
}

# harmon-init#1326, review round 1 (P2, confirmed): the exempt ceiling has
# three producers — the v2 resolve path, the two historical decoders, and the
# absent-policy fallback — and only the v1 decoder was exercised above. A
# regression in either of the others would have left the targeted suite green.
# The pre-v1 legacy shape had no coverage in this suite at all, so this closes
# a pre-existing gap as well as the one this change introduced.
legacy_policy="$tmp/historical-legacy.toml"
cat >"$legacy_policy" <<'TOML'
default_rigor = "standard"
default_method = "plan"

[rigor.standard]
challenge = 3
review = 3
shepherd = 4
min_rounds = 1

[method.plan]
topology = "single-agent"
planning = "explicit"
delegation = "optional"
human_gates = []
description = "Historical plan"
TOML
legacy_resolved="$(node scripts/devflow-policy.mjs resolve \
    --policy .devflow.toml \
    --merge-base-policy "$legacy_policy" \
    --merge-base-registry agent-registry.json \
    --taskfile-dir . \
    --json)"
printf '%s' "$legacy_resolved" | jq -e '
    .source == "merge-base-historical-decode:legacy" and
    (.stages.integration | has("expected_activity") | not) and
    .rounds.integration == 4 and
    .rounds.integration_exempt == 0 and
    (.rounds | has("full_gate_runs")) and .rounds.full_gate_runs == null and
    (.gates | has("max_concurrent_full_gates")) and .gates.max_concurrent_full_gates == null
' >/dev/null || {
    echo "FAIL: legacy merge-base decode must resolve integration_exempt to 0" >&2
    exit 1
}

# The absent-policy fallback is the other untested producer. It is the promised
# stable vocabulary a deleted or unreadable .devflow.toml falls back to, so its
# exempt ceiling must track its charged one exactly as the operating path does.
absent_resolved="$(node scripts/devflow-policy.mjs resolve \
    --policy "$tmp/does-not-exist.toml" \
    --registry agent-registry.json \
    --taskfile-dir . \
    --json)"
printf '%s' "$absent_resolved" | jq -e '
    .rounds.integration_exempt == .rounds.integration and
    .rounds.integration_exempt > 0 and
    (.rounds | has("full_gate_runs")) and .rounds.full_gate_runs == null and
    (.gates | has("max_concurrent_full_gates")) and .gates.max_concurrent_full_gates == null
' >/dev/null || {
    echo "FAIL: absent-policy fallback must expose integration_exempt == integration" >&2
    exit 1
}

# Family, harness, and model tier must intersect in one executable tuple.
# Qwen can run through qwen-code and Claude has an apex model, but qwen-code
# cannot execute Claude and Qwen has no apex model; independent existence
# checks would accept this impossible role configuration.
reset_policy
replace_in_table role.implementer \
    'families  = ["claude", "gpt", "gemini"]' \
    'families  = ["qwen", "claude"]'
replace_in_table role.implementer \
    'harnesses = ["claude-code", "codex-cli", "antigravity"]' \
    'harnesses = ["qwen-code"]'
replace_in_table rigor.standard 'orchestrator_tier = "frontier"' 'orchestrator_tier = "apex"'
replace_in_table rigor.standard 'implementer_tier  = "standard"' 'implementer_tier  = "apex"'
replace_in_table rigor.standard 'challenger_tier   = "frontier"' 'challenger_tier   = "apex"'
replace_in_table rigor.standard 'reviewer_tier     = "standard"' 'reviewer_tier     = "apex"'
if resolve_reader --strategy oneshot 2>/dev/null; then
    echo "FAIL: JS reader accepted a role with no executable family/harness/tier tuple" >&2
    exit 1
fi
# harmon-init#1449, review round 2 (R2-F1): every capability check in
# crossValidate reads the AUTHORED role tier through authoredTierOf(). A site
# reverted to the input-driven `.tier` turns an issue whose derived tier no
# family can serve into a hard cross-validation error instead of the
# tier-unachievable advisory. The v2 corpus must kill each reversion.
reset_policy
cp scripts/devflow-policy.mjs "$tmp/pristine.devflow-policy.mjs"
reader_reversion_is_killed() {
    name="$1"
    case_name="$2"
    python3 - "$3" "$4" <<'PY'
import pathlib
import sys

path = pathlib.Path("scripts/devflow-policy.mjs")
text = path.read_text()
old, new = sys.argv[1:]
if text.count(old) != 1:
    raise SystemExit(f"expected exactly one occurrence of {old!r}, found {text.count(old)}")
path.write_text(text.replace(old, new, 1))
PY
    if python3 scripts/test-devflow-conformance.py \
        --fixture .devflow-conformance-v2.json \
        --config .devflow.toml >"$tmp/$name.out" 2>&1; then
        echo "FAIL: v2 corpus did not kill reader reversion: $name" >&2
        exit 1
    fi
    if ! grep -q "$case_name" "$tmp/$name.out"; then
        echo "FAIL: reader reversion $name was not killed by $case_name" >&2
        cat "$tmp/$name.out" >&2
        exit 1
    fi
    cp "$tmp/pristine.devflow-policy.mjs" scripts/devflow-policy.mjs
}
reader_reversion_is_killed council-input-tier \
    unachievable-derived-tier-stays-advisory-under-council \
    'sameTier(model.tier, authoredTierOf(resolved.roles.implementer)))' \
    'sameTier(model.tier, resolved.roles.implementer.tier))'
reader_reversion_is_killed pool-input-tier \
    unachievable-derived-tier-stays-advisory-with-a-stage-pool \
    'tier: authoredTierOf(roleConfig),' \
    'tier: roleConfig.tier,'
reader_reversion_is_killed role-input-tier \
    matrix-corner-xs-trivial-derives-micro \
    'const authoredTier = authoredTierOf(r)' \
    'const authoredTier = r.tier'
# A chosen rigor never decides the implementer tier over a derived Tier, and
# still decides when the Tier cannot be computed (ADR 2026-12-26).
reader_reversion_is_killed rigor-outranks-derived-tier \
    derived-tier-above-rigor-label \
    "} else if (role === 'implementer') {" \
    "} else if (role === 'implementer' && !rigorChosen) {"
reader_reversion_is_killed uncomputable-tier-stops-a-chosen-rigor \
    chosen-rigor-decides-when-the-tier-cannot-be-computed \
    "issue.status === 'indeterminate' && !rigorChosen" \
    "issue.status === 'indeterminate'"
# Each vector must isolate its intended guard, rather than be rejected by
# an unrelated usage check or a present branch policy's registry requirement.
reader_reversion_is_killed empty-merge-base-conflict \
    empty-merge-base-policy-conflicts-with-absent-flag \
    "args['merge-base-policy'] !== undefined && args['merge-base-policy-absent']" \
    "args['merge-base-policy'] && args['merge-base-policy-absent']"
reader_reversion_is_killed malformed-rigor-source \
    malformed-rigor-source-is-usage \
    "if (!['operator', 'label'].includes(args['rigor-source'])) {" \
    'if (false) {'
reader_reversion_is_killed merge-base-registry-required \
    deleted-branch-policy-and-omitted-merge-base-registry-is-indeterminate \
    $'    doc !== null ||\n    usesMergeBase ||' \
    '    doc !== null ||'
# The bottom-rung alias (ADR 2026-12-20): each guard is killed by its corpus case.
reader_reversion_is_killed tier-alias-canonicalization \
    local-matrix-cell-resolves-as-micro \
    '  return alias !== null && value === alias ? ladder[0] : value' \
    '  return value'
reader_reversion_is_killed mixed-tier-order-refusal \
    tier-order-naming-both-spellings-is-refused \
    '  if (isAcceptedTierOrder(tierOrder)) return' \
    '  if (Array.isArray(tierOrder)) return'
reader_reversion_is_killed legacy-tier-order-acceptance \
    previous-ladder-with-local-is-accepted-unchanged \
    '  return sameLadder(order, BUILTIN_TIER_ORDER) || sameLadder(order, LEGACY_TIER_ORDER)' \
    '  return sameLadder(order, BUILTIN_TIER_ORDER)'
reader_reversion_is_killed unknown-stage-table \
    unknown-stage-table-is-refused \
    "    requireClosedTable(doc.stage, STAGES, [], '[stage]')" \
    '    if (false) requireClosedTable(doc.stage, STAGES, [], "[stage]")'

reset_policy
append_text $'\n[stage.integraton]\nreview_trigger = "with-push"\n'
if resolve_reader 2>"$tmp/unknown-stage.err"; then
    echo "FAIL: JS reader accepted an unknown [stage.*] table" >&2
    exit 1
fi
grep -Fq 'devflow-policy: [stage] has invalid keys; unsupported: integraton (known: implement, challenge, review, integration)' "$tmp/unknown-stage.err" || {
    echo "FAIL: [stage] refusal did not name the known stages" >&2
    cat "$tmp/unknown-stage.err" >&2
    exit 1
}
echo "devflow v2 mutation guards OK"
