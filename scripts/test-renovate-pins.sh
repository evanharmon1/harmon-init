#!/usr/bin/env bash
# test-renovate-pins.sh — every `# renovate:`-annotated shell pin must actually
# be extractable by the manager that is supposed to manage it.
#
# Four ways a pin silently stops updating (or updates wrong), all of which look
# fine in review and produce NO error from Renovate — it just skips the
# dependency or splits it across PRs:
#   1. quoted value      FOO_VERSION="1.2.3"  -> currentValue is `"1.2.3"`,
#                        which pep440/semver reject
#   2. non-adjacent      a comment between `# renovate:` and the assignment
#                        breaks the `\s+` join
#   3. unmatched path    the file is not covered by any managerFilePatterns
#                        (template scripts carry jinja in the FILENAME)
#   4. split groups      the root and template/ copies of the same dep resolve
#                        to different packageRules groupNames, so Renovate opens
#                        two PRs that each update only one twin — and each PR
#                        fails test:dogfood-parity (PRs #405/#406/#407,
#                        2026-07-28)
#
# Rather than re-describe the rules, this runs the regexes the repo actually
# ships, so the test cannot drift from the config.
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo_root"

echo "==> task ci reaches the explicit strict Renovate configuration gate"
ci_plan="$(task --dry ci 2>&1)" || {
    echo "task --dry ci failed" >&2
    exit 1
}
grep -Fq './scripts/test-renovate-config.sh' <<<"$ci_plan" || {
    echo "task ci does not run test:renovate-config" >&2
    exit 1
}
if grep -Fq 'HARMON_INIT_VALIDATE_RENOVATE' Taskfile.yml; then
    echo "Taskfile.yml still relies on task-scoped env propagation for strict Renovate validation" >&2
    exit 1
fi

python3 - <<'PY'
import copy, json, re, subprocess, sys, pathlib

def read_config_source(path):
    raw = pathlib.Path(path).read_text(encoding="utf-8")
    if pathlib.Path(path).suffix == ".jinja":
        # The offline pin guard checks the default inline policy. The strict
        # Renovate gate renders and resolves the opt-in branch with Renovate.
        raw = raw.split("\n[% else %]\n", 1)[1].replace("},[% endif +%]\n", "},\n", 1)
    return raw

def load_shell_manager(path, probe="scripts/example.sh"):
    """The `FOO_VERSION=` manager that covers shell SCRIPTS.

    Selected by managerFilePatterns rather than by being first in the list.
    There is more than one `_VERSION=` manager now — images/devcontainer/
    versions.env has its own — and "first wins" silently returned that one the
    moment it was declared earlier in the file, reporting every genuinely
    covered scripts/*.sh pin as invisible to Renovate. Order in customManagers
    means nothing to Renovate, so it must mean nothing here either.
    """
    raw = read_config_source(path)
    # The template config is jinja-templated, so it is not always valid JSON;
    # pull the manager out textually and fall back to a JSON parse when clean.
    try:
        cfg = json.loads(raw)
        mgrs = cfg.get("customManagers", [])
    except json.JSONDecodeError:
        mgrs = []
        for m in re.finditer(r'\{[^{}]*"matchStrings"\s*:\s*\[[^\]]*\][^{}]*\}', raw, re.S):
            try:
                mgrs.append(json.loads(m.group(0)))
            except json.JSONDecodeError:
                pass
    for m in mgrs:
        if not any("_VERSION=" in s for s in m.get("matchStrings", [])):
            continue
        pats = [re.compile(x.strip("/")) for x in m.get("managerFilePatterns", [])]
        if any(rx.search(probe) for rx in pats):
            return m
    return None

def js_to_py(rx):
    return rx.replace("(?<", "(?P<")

errors = []

# CI and the strict-validation dispatcher must cover the same profile set.
# This keeps a new matrix entry from silently taking an unsupported path.
workflow = pathlib.Path(".github/workflows/build.yml").read_text(encoding="utf-8")
matrix_match = re.search(r"profile:\s*\[([^]]+)\]", workflow)
dispatcher = pathlib.Path("scripts/test-renovate-config.sh").read_text(encoding="utf-8")
profiles_match = re.search(r"profiles=\(([^)]+)\)", dispatcher)
if not matrix_match or not profiles_match:
    errors.append("unable to read template-test matrix or strict-validation profiles")
else:
    matrix_profiles = [item.strip() for item in matrix_match.group(1).split(",")]
    strict_profiles = profiles_match.group(1).split()
    if matrix_profiles != strict_profiles:
        errors.append(
            "template-test matrix profiles do not match test:renovate-config: "
            f"matrix={matrix_profiles!r}, strict={strict_profiles!r}"
        )
if './scripts/test-template-update.sh renovate-config' not in dispatcher:
    errors.append("test:renovate-config does not validate the update profile's rendered config")
if 'renovate-config-validator --strict renovate.json' not in dispatcher:
    errors.append("test:renovate-config does not strictly validate the root renovate.json")
if "command -v npx" not in dispatcher:
    errors.append("test:renovate-config does not require npx before strict validation")
for strict_path in ("scripts/test-template.sh", "scripts/test-template-update.sh"):
    strict_script = pathlib.Path(strict_path).read_text(encoding="utf-8")
    if "skipping strict Renovate configuration validation" in strict_script:
        errors.append(f"{strict_path}: strict Renovate validation still skips when npx is unavailable")
if 'required npx "strict Renovate configuration validation"' in pathlib.Path("scripts/test-template.sh").read_text(encoding="utf-8"):
    errors.append("scripts/test-template.sh: strict Renovate validation still uses the fail-open optional-tool helper")

root_mgr = load_shell_manager("renovate.json")
tmpl_mgr = load_shell_manager("template/renovate.json.jinja")
if not root_mgr:
    errors.append("renovate.json: no shell-variable custom manager found")
if not tmpl_mgr:
    errors.append("template/renovate.json.jinja: no shell-variable custom manager found")

ANNOT = re.compile(r"^\s*#\s*renovate:\s*datasource=", re.M)

def rendered(path):
    """Path as it appears in a GENERATED repo: no `template/` prefix, no jinja
    in the filename. The template config's patterns are anchored at the
    generated repo root, so they must be tested against this form."""
    return re.sub(r"\[%.*?%\]", "", path).removeprefix("template/")

for p in sorted(pathlib.Path(".").glob("scripts/*.sh")) + sorted(
    pathlib.Path("template/scripts").iterdir() if pathlib.Path("template/scripts").is_dir() else []
):
    if not p.is_file():
        continue
    text = p.read_text(encoding="utf-8", errors="replace")
    if not ANNOT.search(text):
        continue

    is_template = str(p).startswith("template/")
    mgr = tmpl_mgr if is_template else root_mgr
    # The root config must ALSO see template sources — that is how harmon-init
    # gets bump PRs for the pins it ships downstream.
    configs = [("template/renovate.json.jinja", mgr, rendered(str(p)))] if is_template else []
    configs.append(("renovate.json", root_mgr, str(p)))

    n_annot = len(ANNOT.findall(text))

    # Quoting is a property of the FILE, not of any one config, so check it once
    # — otherwise a template file (checked against both configs) reports twice.
    for cfg_name, m, _ in configs:
        if m:
            for mo in re.finditer(js_to_py(m["matchStrings"][0]), text):
                val = mo.group("currentValue")
                if val.startswith('"') or val.startswith("'"):
                    errors.append(
                        f"{p}: pin value {val} is quoted; quotes end up inside currentValue"
                    )
            break

    for cfg_name, m, path_for_match in configs:
        if not m:
            continue
        matched = len(re.findall(js_to_py(m["matchStrings"][0]), text))
        if matched < n_annot:
            errors.append(
                f"{p}: {n_annot} '# renovate:' annotation(s) but {matched} extractable by "
                f"{cfg_name} — check adjacency (no comment between annotation and "
                f"assignment) and that the value is unquoted"
            )
        pats = [re.compile(x.strip("/")) for x in m.get("managerFilePatterns", [])]
        if pats and not any(rx.search(path_for_match) for rx in pats):
            errors.append(
                f"{p}: not matched by any managerFilePatterns in {cfg_name} "
                f"(tested as {path_for_match!r}) — the pin is invisible to Renovate"
            )

# ── Dockerfile ARG pins ──────────────────────────────────────────────────────
# Same adjacency failure, Dockerfile syntax: a comment between `# renovate:`
# and its `ARG` leaves the pin unextracted, so it never updates and any
# packageRules hold on it is inert (HERDR_VERSION sat at 0.8.2 that way).
# Every annotation must START a match of some manager whose
# managerFilePatterns cover the file — the version manager or the digest one.
def load_managers(path):
    raw = read_config_source(path)
    try:
        return json.loads(raw).get("customManagers", [])
    except json.JSONDecodeError:
        found = []
        for m in re.finditer(r'\{[^{}]*"matchStrings"\s*:\s*\[[^\]]*\][^{}]*\}', raw, re.S):
            try:
                found.append(json.loads(m.group(0)))
            except json.JSONDecodeError:
                pass
        return found

DOCKER_ANNOT = re.compile(r"^[ \t]*(#\s*renovate:\s*datasource=)", re.M)
all_mgrs = {cfg: load_managers(cfg) for cfg in ("renovate.json", "template/renovate.json.jinja")}
docker_files = subprocess.run(
    ["git", "ls-files", "-z", "*Dockerfile", "*Dockerfile.jinja"],
    capture_output=True, text=True, check=True,
).stdout.split("\0")
docker_files = [p for p in docker_files if p]
for p in docker_files:
    text = pathlib.Path(p).read_text(encoding="utf-8", errors="replace")
    # Position at the `#`, where a manager match starts: ANNOT's leading
    # `^\s*` would otherwise swallow indentation and preceding blank lines.
    annots = [mo.start(1) for mo in DOCKER_ANNOT.finditer(text)]
    if not annots:
        continue
    configs = [("renovate.json", p)]
    if p.startswith("template/"):
        configs.insert(0, ("template/renovate.json.jinja", rendered(p)))
    for cfg_name, path_for_match in configs:
        starts = set()
        covered = False
        for m in all_mgrs[cfg_name]:
            pats = [re.compile(x.strip("/")) for x in m.get("managerFilePatterns", [])]
            if not any(rx.search(path_for_match) for rx in pats):
                continue
            covered = True
            for ms in m.get("matchStrings", []):
                for mo in re.finditer(js_to_py(ms), text):
                    starts.add(mo.start())
                    val = mo.groupdict().get("currentValue") or ""
                    if val[:1] in ('"', "'"):
                        line = text.count("\n", 0, mo.start()) + 1
                        errors.append(f"{p}:{line}: pin value {val} is quoted; quotes end up inside currentValue")
        if not covered:
            errors.append(f"{p}: not matched by any managerFilePatterns in {cfg_name} — its pins are invisible to Renovate")
            continue
        for pos in annots:
            if pos not in starts:
                line = text.count("\n", 0, pos) + 1
                errors.append(
                    f"{p}:{line}: '# renovate:' annotation not extractable by {cfg_name} — "
                    f"check adjacency (no comment between annotation and ARG) and that the value is unquoted"
                )

# ── Composite actions: `<tool>_version:` inputs and `uses:` SHA pins ────────
# Same silent-rot failure mode, different syntax — and the template's
# action.yml.jinja is the worst case: the NATIVE github-actions manager cannot
# parse the .jinja extension, so a pin no customManager matches is frozen
# forever with nothing reporting it. Checked against the ROOT config, which is
# the one Renovate runs here; the rendered side is asserted by
# scripts/test-template.sh.
try:
    root_cfg = json.loads(pathlib.Path("renovate.json").read_text(encoding="utf-8"))
except json.JSONDecodeError as exc:
    root_cfg = {"customManagers": []}
    errors.append(f"renovate.json does not parse: {exc}")

USES_SHA = re.compile(r"uses: \S+@[0-9a-f]{40} # v?[0-9]")

# Moving tags can split one SHA into separate digest and release updates.
# Check both layers independently of manager extraction, including non-v tags.
ACTION_PIN = re.compile(r"^\s*(?:-\s+)?uses:\s+[\w.-]+/[\w./-]+@[0-9a-f]{40}\b(.*)")

def lines_of(rx, text):
    return {text[: mo.start()].count("\n") + 1 for mo in rx.finditer(text)}

for p in (
    sorted(pathlib.Path(".").glob(".github/actions/*/action.y*ml"))
    + sorted(pathlib.Path(".").glob("template/.github/actions/*/action.y*ml*"))
    # Workflows have the same two failure modes — and the template side is the
    # worst case again: conditional filenames (`…yml[% endif %].jinja`) fall out
    # of a manager pattern anchored at `\.ya?ml(\.jinja)?$` and every pin in the
    # file silently freezes.
    + sorted(pathlib.Path(".").glob(".github/workflows/*.y*ml"))
    + sorted(pathlib.Path(".").glob("template/.github/workflows/*"))
):
    text = p.read_text(encoding="utf-8", errors="replace")
    rel = str(p)
    for number, line in enumerate(text.splitlines(), 1):
        pin = ACTION_PIN.match(line)
        if pin and not re.fullmatch(r"\s+#\s+v?\d+\.\d+\.\d+\s*", pin.group(1)):
            errors.append(f"{p}:{number}: SHA-pinned action needs an exact release tag (# vX.Y.Z or # X.Y.Z)")

    seen = set()
    for m in root_cfg.get("customManagers", []):
        pats = [re.compile(x.strip("/")) for x in m.get("managerFilePatterns", [])]
        if not any(rx.search(rel) for rx in pats):
            continue
        for s in m.get("matchStrings", []):
            seen |= lines_of(re.compile(js_to_py(s)), text)

    for line in sorted(lines_of(ANNOT, text) - seen):
        errors.append(
            f"{p}:{line}: '# renovate:' pin is not extractable by any customManager "
            f"in renovate.json — it will never be updated"
        )
    # Only .jinja files need a customManager for `uses:` SHAs; Renovate's native
    # github-actions manager already reads plain action.yml.
    if rel.endswith(".jinja"):
        for line in sorted(lines_of(USES_SHA, text) - seen):
            errors.append(
                f"{p}:{line}: SHA-pinned `uses:` is invisible to renovate.json — the "
                f"native github-actions manager cannot read .jinja, so nothing updates it"
            )

# ── Group consistency: a root file and its template twin must resolve to the
# SAME packageRules group for every dep they both pin ─────────────────────────
# packageRules are evaluated in order with later rules overriding earlier ones;
# matchFileNames is minimatch-style. Twins in different groups mean Renovate
# opens two PRs that each update only one copy — and each fails
# test:dogfood-parity. A dep pinned in a root file but not extractable from its
# twin is the same failure via rot: only the root copy ever gets bumped.
# (Cross-FILE splits — e.g. gitleaks pinned in both the Dockerfile [Devcontainer
# group] and the composite action [GitHub Actions group] — are intentional and
# parity-safe: each PR still updates both twins of the files it touches.)

def glob_to_re(pat):
    out, i = "", 0
    while i < len(pat):
        if pat[i : i + 2] == "**":
            out, i = out + ".*", i + 2
        elif pat[i] == "*":
            out, i = out + "[^/]*", i + 1
        else:
            out, i = out + re.escape(pat[i]), i + 1
    return re.compile("^" + out + "$")

def match_file_patterns(patterns, path):
    negatives = [glob_to_re(pattern[1:]) for pattern in patterns if pattern.startswith("!")]
    if any(rx.match(path) for rx in negatives):
        return False
    positives = [glob_to_re(pattern) for pattern in patterns if not pattern.startswith("!")]
    return not positives or any(rx.match(path) for rx in positives)

def resolve_group(cfg, path, dep, datasource, manager="custom.regex"):
    group = None
    for rule in cfg.get("packageRules", []):
        if "matchManagers" in rule and manager not in rule["matchManagers"]:
            continue
        if "matchDatasources" in rule and datasource not in rule["matchDatasources"]:
            continue
        if "matchDepTypes" in rule:
            continue  # regex-managed pins carry no depType
        names = rule.get("matchPackageNames")
        if names:
            if f"!{dep}" in names:
                continue
            positive_names = [name for name in names if not name.startswith("!")]
            if positive_names and "*" not in positive_names and dep not in positive_names:
                continue
        globs = rule.get("matchFileNames")
        if globs and not match_file_patterns(globs, path):
            continue
        if "groupName" in rule:
            group = rule["groupName"]
    return group

def extract_pins(cfg, path, text):
    """(dep, datasource) pairs every custom manager in cfg extracts from path."""
    pins = set()
    for m in cfg.get("customManagers", []):
        pats = [re.compile(x.strip("/")) for x in m.get("managerFilePatterns", [])]
        if not any(rx.search(path) for rx in pats):
            continue
        for s in m.get("matchStrings", []):
            for mo in re.finditer(js_to_py(s), text):
                gd = mo.groupdict()
                pins.add((gd["depName"], gd.get("datasource") or m.get("datasourceTemplate")))
    return pins

def twin_name(path):
    """Root-layer path a template file is the twin of: strip the template/
    prefix, jinja conditionals in the name, and a trailing .jinja extension."""
    name = rendered(path)
    return name[: -len(".jinja")] if name.endswith(".jinja") else name

SWEEP = [
    ".skills-sync.yaml",
    "Taskfile.yml",
    "images",
    ".devcontainer",
    ".github",
    "scripts",
    "taskfiles",
    "template",
]
file_pins = {}  # path -> {(dep, datasource), ...}
for top in SWEEP:
    base = pathlib.Path(top)
    files = [base] if base.is_file() else sorted(p for p in base.rglob("*") if p.is_file()) if base.is_dir() else []
    for p in files:
        text = p.read_text(encoding="utf-8", errors="replace")
        if ANNOT.search(text):
            file_pins[str(p)] = extract_pins(root_cfg, str(p), text)

# Pins that deliberately differ between the dogfood root and template twin.
# Keep this narrow and name the reason inline rather than growing a general
# opt-out; the default for every other pin stays "must have a twin."
INTENTIONALLY_UNPAIRED_PINS = set()
INTENTIONALLY_UNPAIRED_TWIN_PINS = {
    # The root action pins the pnpm version harmon-init dogfoods. Its exact
    # template twin leaves pnpm/action-setup's version input unset so it can
    # honor each consumer's packageManager declaration instead.
    (
        ".github/actions/setup/action.yml",
        "template/.github/actions/setup/action.yml.jinja",
        "pnpm",
    ),
}

template_setup = pathlib.Path("template/.github/actions/setup/action.yml.jinja").read_text(encoding="utf-8")
template_setup_lines = template_setup.splitlines()
pnpm_step = next(
    (i for i, line in enumerate(template_setup_lines) if "- uses: pnpm/action-setup@" in line),
    None,
)
if pnpm_step is None:
    errors.append("template setup action is missing pnpm/action-setup")
else:
    pnpm_step_body = []
    for line in template_setup_lines[pnpm_step + 1 :]:
        if line.startswith("    - "):
            break
        pnpm_step_body.append(line)
    if any(re.match(r"^\s+version\s*:", line) for line in pnpm_step_body):
        errors.append(
            "template setup action must leave pnpm/action-setup's version unset "
            "so each consumer's packageManager declaration remains authoritative"
        )

twin_of = {twin_name(p): p for p in file_pins if p.startswith("template/")}
for root_path, root_pins in sorted(file_pins.items()):
    if root_path.startswith("template/"):
        continue
    tmpl_path = twin_of.get(root_path)
    if not tmpl_path:
        continue
    for dep, ds in sorted(root_pins - file_pins[tmpl_path]):
        if dep in INTENTIONALLY_UNPAIRED_PINS or (
            root_path,
            tmpl_path,
            dep,
        ) in INTENTIONALLY_UNPAIRED_TWIN_PINS:
            continue
        errors.append(
            f"{dep}: pinned in {root_path} but not extractable from its twin "
            f"{tmpl_path} — Renovate bumps only the root copy: a verbatim twin "
            f"then fails test:dogfood-parity, a .jinja twin silently ships the "
            f"stale pin downstream (check managerFilePatterns against the "
            f"jinja-carrying path)"
        )
    for dep, ds in sorted(root_pins & file_pins[tmpl_path]):
        g_root = resolve_group(root_cfg, root_path, dep, ds)
        g_tmpl = resolve_group(root_cfg, tmpl_path, dep, ds)
        if g_root != g_tmpl:
            errors.append(
                f"{dep}: {root_path} resolves to group {g_root!r} but its twin "
                f"{tmpl_path} resolves to {g_tmpl!r} — Renovate splits the bump "
                f"across two PRs, each updating only one twin (verbatim twins "
                f"then fail test:dogfood-parity)"
            )

# The root-only producer pins must land in the same reviewed Devcontainer batch;
# generated repositories have no images/devcontainer/ source and therefore no
# corresponding template rule.
producer_group = resolve_group(
    root_cfg,
    "images/devcontainer/Dockerfile",
    "semgrep",
    "pypi",
)
if producer_group != "Devcontainer":
    errors.append(
        "root config: semgrep in images/devcontainer/Dockerfile resolves to "
        f"group {producer_group!r}, expected 'Devcontainer'"
    )

# ShellCheck's shared-image and setup-action pins must bump together or the
# version-parity guard rejects each separately generated Renovate PR.
for datasource in ("github-releases", "github-release-attachments"):
    groups = {
        resolve_group(root_cfg, path, "koalaman/shellcheck", datasource)
        for path in (
            "images/devcontainer/versions.env",
            ".github/actions/setup/action.yml",
            "template/.github/actions/setup/action.yml.jinja",
        )
    }
    if groups != {"CI lint tools"}:
        errors.append(f"shellcheck {datasource} pins resolve to split groups: {groups!r}")

# The root-only Renovate validator is CI tooling, not part of the devcontainer
# toolchain. The broad scripts/** rule must explicitly leave it ungrouped.
validator_group = resolve_group(
    root_cfg,
    "scripts/test-template.sh",
    "renovate",
    "npm",
)
if validator_group is not None:
    errors.append(
        "root config: renovate in scripts/test-template.sh resolves to "
        f"group {validator_group!r}, expected no group"
    )

# ── Template config: rendered packageRules route consumer pins correctly ────
# The generated repo has no parity gate, so the requirement is the opposite
# shape: devcontainer-coupled pins batch into the Devcontainer group (semgrep
# is pinned in BOTH the Dockerfile and run-semgrep.sh and must move in one PR),
# while unrelated script pins (markdownlint-cli2, pip-audit) stay out of it.

def render_template_config(answers):
    raw = read_config_source("template/renovate.json.jinja")
    rendered = re.sub(
        r"\[%[-+]?\s*if (\w+)\s*%\](.*?)\[%[-+]?\s*endif\s*[-+]?%\]",
        lambda m: m.group(2) if answers.get(m.group(1)) else "",
        raw,
        flags=re.S,
    )
    return json.loads(rendered)

ALL_ON = dict.fromkeys(
    ["use_skills_sync", "devcontainer", "include_ansible", "use_node", "use_python", "include_terraform", "use_foreman"], True
)
try:
    tmpl_on = render_template_config(ALL_ON)
    tmpl_off = render_template_config({**ALL_ON, "devcontainer": False})
    tmpl_python_off = render_template_config({**ALL_ON, "use_python": False})
except json.JSONDecodeError as exc:
    tmpl_on = tmpl_off = tmpl_python_off = None
    errors.append(f"template/renovate.json.jinja does not render to valid JSON: {exc}")

# Bare version inputs must exclude YAML syntax from the version while keeping
# annotation metadata. Run the shipped patterns, selected by their file scope.
preset_cfg = json.loads(pathlib.Path("renovate/default.json").read_text(encoding="utf-8"))

# Only the root bootstrap image may proceed without a release timestamp.
bootstrap_exception = {
    "matchDatasources": ["docker"],
    "matchUpdateTypes": ["digest"],
    "matchPackageNames": ["ubuntu"],
    "matchFileNames": [".github/workflows/remote-bootstrap.yml"],
    "minimumReleaseAgeBehaviour": "timestamp-optional",
    "prBodyNotes": [
        "Verify the proposed Ubuntu digest and its publication time on [Docker Hub](https://hub.docker.com/_/ubuntu/tags?name=24.04). Hold this PR if the digest does not match, its age is unknown, or it is less than three days old."
    ],
}
for label, cfg in (("root", root_cfg), ("preset", preset_cfg), ("template", tmpl_on),
                   ("template-off", tmpl_off), ("template-no-python", tmpl_python_off)):
    if cfg is None:
        continue
    exceptions = [
        {key: value for key, value in rule.items() if key != "description"}
        for rule in [cfg, *cfg.get("packageRules", [])]
        if rule.get("minimumReleaseAgeBehaviour") == "timestamp-optional"
    ]
    if exceptions != ([bootstrap_exception] if label == "root" else []):
        errors.append(f"{label}: timestamp-optional must be confined to root bootstrap Ubuntu digests")

bare_patterns = set()
for label, cfg in (("root", root_cfg), ("preset", preset_cfg), ("template", tmpl_on)):
    if cfg is None:
        continue
    for path in (".github/workflows/fixture.yml", ".github/actions/fixture/action.yml"):
        managers = [m for m in cfg["customManagers"]
                    if any(re.search(p.strip("/"), path) for p in m["managerFilePatterns"])
                    and any("version:\\s*" in x for x in m["matchStrings"])]
        if len(managers) != 1:
            errors.append(f"{label}: expected one bare-version manager for {path}")
            continue
        pattern = next(x for x in managers[0]["matchStrings"] if "version:\\s*" in x)
        bare_patterns.add(pattern)
        for quote in ("", "'", '\"'):
            for metadata in ("", " extractVersion=^v(?<version>.+)$"):
                fixture = f"# renovate: datasource=github-releases depName=go-task/task{metadata}\nversion: {quote}3.44.1{quote}"
                match = re.search(js_to_py(pattern), fixture)
                expected = dict(datasource="github-releases", depName="go-task/task", currentValue="3.44.1", extractVersion="^v(?<version>.+)$" if metadata else None)
                if match is None or match.groupdict() != expected:
                    errors.append(f"{label}: bare-version extraction failed for {path}: {fixture!r}")
if len(bare_patterns) != 1:
    errors.append("root/preset/rendered template bare-version patterns differ")

if tmpl_on:
    for path, dep, ds, want in [
        ("scripts/devcontainer-assert.sh", "@devcontainers/cli", "npm", "Devcontainer"),
        ("scripts/devcontainer-smoke.sh", "@devcontainers/cli", "npm", "Devcontainer"),
        ("scripts/run-semgrep.sh", "semgrep", "pypi", "Devcontainer"),
        (".devcontainer/Dockerfile", "semgrep", "pypi", "Devcontainer"),
        ("scripts/markdownlint.sh", "markdownlint-cli2", "npm", "Formatters"),
        ("scripts/python-audit.sh", "pip-audit", "pypi", None),
    ]:
        got = resolve_group(tmpl_on, path, dep, ds)
        if got != want:
            errors.append(
                f"template config (devcontainer=true): {dep} in {path} resolves to "
                f"group {got!r}, expected {want!r}"
            )
if tmpl_off and resolve_group(tmpl_off, "scripts/run-semgrep.sh", "semgrep", "pypi") is not None:
    errors.append(
        "template config (devcontainer=false): semgrep in scripts/run-semgrep.sh "
        "should be ungrouped when no Devcontainer rule is rendered"
    )

# Assert the identities of all image release-attachment digests Renovate extracts.
root_cfg = json.loads(pathlib.Path("renovate.json").read_text(encoding="utf-8"))
image_path = "images/devcontainer/Dockerfile"
image_text = pathlib.Path(image_path).read_text(encoding="utf-8")
image_managers = [m for m in root_cfg["customManagers"] if any(
    re.search(pattern.strip("/"), image_path) for pattern in m.get("managerFilePatterns", [])
) and any("currentDigest" in pattern for pattern in m.get("matchStrings", []))]
image_matches = [match for manager in image_managers for pattern in manager["matchStrings"]
                 for match in re.finditer(js_to_py(pattern), image_text)]
if len(image_matches) != 6:
    errors.append(f"{image_path}: expected six extractable release attachment digests, found {len(image_matches)}")
expected_image_keys = {
    (dep, arch)
    for dep in ("terraform-linters/tflint", "sinelaw/fresh", "eugenioenko/ttt")
    for arch in ("AMD64", "ARM64")
}
image_keys = set()
for match in image_matches:
    declaration = re.search(r"\bARG [A-Z0-9_]+_SHA256_(AMD64|ARM64)=", match.group(0))
    dep = match.groupdict().get("depName")
    if not declaration or not dep:
        errors.append(f"{image_path}: unable to identify extracted release attachment: {match.group(0)!r}")
        continue
    image_keys.add((dep, declaration.group(1)))
if image_keys != expected_image_keys:
    errors.append(f"{image_path}: release attachment identities differ: expected {sorted(expected_image_keys)!r}, found {sorted(image_keys)!r}")
# Both vulnerability feeds, asserted on BOTH layers. test-template.sh checks the
# rendered project and so cannot see the root copy — exactly the root drift
# AGENTS.md warns test:template will not catch — and this is a security setting
# whose absence is silent: osvVulnerabilityAlerts defaults to false in
# Renovate's schema, so dropping the field disables the feed with every gate
# still green. The two feeds have different reach (Dependabot's carries
# transitive advisories; OSV is direct-only), so neither substitutes for the
# other and both are required.
for label, cfg in [("renovate.json", root_cfg), ("template/renovate.json.jinja", tmpl_on)]:
    if cfg is None:
        continue
    if cfg.get("osvVulnerabilityAlerts") is not True:
        errors.append(f"{label}: osvVulnerabilityAlerts must be true")
    if cfg.get("vulnerabilityAlerts", {}).get("enabled") is not True:
        errors.append(f"{label}: vulnerabilityAlerts.enabled must be true")

# Root Docker images group specimens (#1994): (package, update type) pairs, all
# at .github/workflows/remote-bootstrap.yml. ubuntu's major is held separately.
DOCKER_GROUP_CASES = [("ubuntu", u) for u in ("minor", "patch", "pin", "digest")] + [
    ("node", u) for u in ("minor", "patch", "pin", "digest", "major")
]

# Check effective rule ordering for representative lockfile updates and majors.
# This deliberately exercises the shipped rules, including package-specific
# formatter and fixture groups, rather than merely counting group names.
def check_lockfile_policy(label, cfg):
    import fnmatch
    rules = cfg.get("packageRules", [])
    supported = {"matchManagers", "matchUpdateTypes", "matchDepTypes", "matchDatasources", "matchFileNames", "matchPackageNames", "matchDepNames"}
    errors_before_validation = len(errors)
    for rule in rules:
        unknown = {k for k in rule if k.startswith("match")} - supported
        if unknown:
            errors.append(f"{label}: unsupported finite policy matcher(s): {sorted(unknown)}")
        if any("**/" in pattern for pattern in rule.get("matchFileNames", [])):
            errors.append(f"{label}: unsupported globstar-directory filename pattern: {rule['matchFileNames']!r}")
        for field in ("matchDatasources", "matchDepTypes", "matchDepNames"):
            if any(any(c in value for c in "*!?[]{}()/\\") for value in rule.get(field, [])):
                errors.append(f"{label}: unsupported non-literal {field} selector: {rule[field]!r}")
        if any(any(c in value for c in "*!?[]{}()/\\") for value in rule.get("matchManagers", [])):
            errors.append(f"{label}: unsupported non-literal matchManagers selector: {rule['matchManagers']!r}")
        if any(any(c in p for c in "[]{}?()") or p.lstrip("!").startswith("/") for p in rule.get("matchPackageNames", [])):
            errors.append(f"{label}: unsupported package pattern: {rule['matchPackageNames']!r}")
    if len(errors) != errors_before_validation:
        return
    def names_match(patterns, package):
        # Finite glob subset: no regex, brace expansion, extglobs or character classes.
        positives = [p for p in patterns if not p.startswith("!")]
        negatives = [p[1:] for p in patterns if p.startswith("!")]
        return (not positives or any(fnmatch.fnmatchcase(package.lower(), p.lower()) for p in positives)) and not any(
            fnmatch.fnmatchcase(package.lower(), p.lower()) for p in negatives
        )
    # Renovate's negative-only pattern excludes its target and accepts others.
    if names_match(["!renovate"], "renovate") or not names_match(["!renovate"], "other"):
        errors.append(f"{label}: negated package-name control failed")
    def resolve(manager, update, package, path, dep_type, datasource):
        result = {"groupName": None, "enabled": True, "prBodyNotes": []}
        for rule in rules:
            if "matchManagers" in rule and manager.lower() not in [value.lower() for value in rule["matchManagers"]]:
                continue
            if "matchUpdateTypes" in rule and update not in rule["matchUpdateTypes"]:
                continue
            if "matchDepTypes" in rule and (dep_type is None or dep_type.lower() not in [value.lower() for value in rule["matchDepTypes"]]):
                continue
            if "matchDatasources" in rule and (datasource is None or datasource.lower() not in [value.lower() for value in rule["matchDatasources"]]):
                continue
            if "matchFileNames" in rule and not match_file_patterns([p.lower() for p in rule["matchFileNames"]], path.lower()):
                continue
            if "matchPackageNames" in rule and not names_match(rule["matchPackageNames"], package):
                continue
            # Literal-only (validated above); every case here uses the package
            # name as its depName, as Renovate does for these managers.
            if "matchDepNames" in rule and package not in rule["matchDepNames"]:
                continue
            result.update({k: rule[k] for k in ("groupName", "enabled", "allowedVersions", "dependencyDashboardApproval", "minimumReleaseAge", "minimumReleaseAgeBehaviour") if k in rule})
            result["prBodyNotes"].extend(rule.get("prBodyNotes", []))
        return result
    cases = [("npm", "prettier", "package.json", "devDependencies", "npm", "npm dependencies"),
             ("npm", "eslint", "package.json", "devDependencies", "npm", "npm dependencies"),
             ("npm", "astro", "package.json", "devDependencies", "npm", "npm dependencies"),
             ("pep621", "black", "pyproject.toml", "dependency-groups", "pypi", "Python dependencies"),
             ("gomod", "example/module", "go.mod", "require", "go", "Go dependencies"),
             ("terraform", "hashicorp/aws", "main.tf", "required_provider", "terraform-provider", "Terraform providers")]
    for manager, dep, path, dep_type, datasource, expected in cases:
        for update in ("minor", "patch", "pin", "digest"):
            actual = resolve(manager, update, dep, path, dep_type, datasource)["groupName"]
            if actual != expected:
                errors.append(f"{label}: {manager} {dep} {update} resolves to {actual!r}, expected {expected!r}")
        if resolve(manager, "major", dep, path, dep_type, datasource)["groupName"] is not None:
            errors.append(f"{label}: {manager} {dep} major must not be grouped")
    if label in ("template/renovate.json.jinja", "template python disabled"):
        reminder = "Run `task fix` and commit the reformat as a separate commit from this dependency bump; do not amend Renovate's commit."
        for update in ("minor", "patch", "pin", "digest", "major"):
            notes = resolve("pep621", update, "black", "pyproject.toml", "dependency-groups", "pypi")["prBodyNotes"]
            if (reminder in notes) != (label == "template/renovate.json.jinja"):
                errors.append(f"{label}: Black formatter reminder has incorrect applicability for {update}")
    if label != "renovate/default.json":
        if resolve("npm", "minor", "typescript", "package.json", "devDependencies", "npm").get("allowedVersions") != "<7.0.0":
            errors.append(f"{label}: TypeScript hold lost")
        if not resolve("npm", "major", "pnpm", "package.json", "packageManager", "npm").get("dependencyDashboardApproval"):
            errors.append(f"{label}: package manager major approval lost")
    if label == "template/renovate.json.jinja" and resolve("npm", "minor", "example", "pnpm-workspace.yaml", "pnpm-workspace.overrides", "npm")["enabled"] is not False:
        errors.append(f"{label}: security override hold lost")
    if label == "renovate.json":
        shared = "images/devcontainer/versions.env"
        for kind in ("minor", "patch"):
            if resolve("custom.regex", kind, "node", shared, None, "node-version")["enabled"]:
                errors.append(f"{label}: Renovate must leave the shared Node pin to the signed updater")
            if not resolve("custom.regex", kind, "node", ".github/actions/setup/action.yml", None, "node-version")["enabled"]:
                errors.append(f"{label}: Node handoff must not disable setup updates")
            if not resolve("custom.regex", kind, "astral-sh/uv", shared, None, "github-releases")["enabled"]:
                errors.append(f"{label}: Node handoff must not disable uv updates")
        if resolve("custom.regex", "minor", "renovate", "scripts/test-template.sh", None, "npm")["groupName"] is not None:
            errors.append(f"{label}: Devcontainer negation must exclude renovate")
        if resolve("custom.regex", "minor", "another-tool", "scripts/test-template.sh", None, "npm")["groupName"] != "Devcontainer":
            errors.append(f"{label}: Devcontainer negation must include other packages")
        for path, dep, expected in (("tests/fixtures/web-astro/package.json", "astro", "web-astro fixture"), ("tests/fixtures/web-app/package.json", "react", "web-app fixture")):
            if resolve("npm", "minor", dep, path, "devDependencies", "npm")["groupName"] != expected:
                errors.append(f"{label}: {path} lost its independent fixture group")
        # Root Docker images group (#1994). Kept out of the `cases` table above
        # on purpose: that table's ecosystems require ungrouped majors, while
        # the root Docker rule groups majors too. Specimen metadata is what
        # pinned Renovate 44.216.5 extracts (manager github-actions, depType
        # container, datasource docker). ubuntu is the image this workflow
        # pins; its lookup files the digest on renovate/docker-images, but the
        # Ubuntu LTS hold disables its majors ("Filtered out 1 disabled
        # update(s)"), so its major leg asserts the hold instead of a group.
        # node, swapped into the same workflow, is the enabled-major specimen:
        # its lookup files the minor on renovate/docker-images and the major
        # on renovate/major-docker-images, with nothing filtered.
        for package, update in DOCKER_GROUP_CASES:
            got = resolve("github-actions", update, package, ".github/workflows/remote-bootstrap.yml", "container", "docker")
            optional = got.get("minimumReleaseAgeBehaviour") == "timestamp-optional"
            if got.get("minimumReleaseAge") != "3 days" or optional != (package == "ubuntu" and update == "digest"):
                errors.append(f"{label}: incorrect release age policy for bootstrap {package} {update}")
            if got["groupName"] != "Docker images":
                errors.append(f"{label}: Docker image {package} {update} in .github/workflows/remote-bootstrap.yml resolves to {got['groupName']!r}, expected 'Docker images'")
            if got["enabled"] is not True:
                errors.append(f"{label}: Docker image {package} {update} in .github/workflows/remote-bootstrap.yml is disabled")
        if resolve("github-actions", "major", "ubuntu", ".github/workflows/remote-bootstrap.yml", "container", "docker")["enabled"] is not False:
            errors.append(f"{label}: Ubuntu LTS hold lost: ubuntu major in .github/workflows/remote-bootstrap.yml is enabled")
    # The Node runtime hold (#2013) selects both runtime extractions and leaves
    # engines.node and @types/node alone. scripts/test-renovate-node-hold.sh
    # proves the extraction side against Renovate itself.
    for manager, path, datasource in (("custom.regex", ".github/actions/setup/action.yml", "node-version"),
                                      ("github-actions", ".github/workflows/ci.yml", "github-releases")):
        if resolve(manager, "major", "node", path, None, datasource).get("allowedVersions") != "<25":
            errors.append(f"{label}: Node runtime hold lost for {manager}")
    for manager, dep, dep_type, datasource in (("npm", "node", "engines", "node-version"),
                                               ("npm", "@types/node", "devDependencies", "npm"),
                                               ("github-actions", "node", "container", "docker")):
        if resolve(manager, "major", dep, "package.json", dep_type, datasource).get("allowedVersions") == "<25":
            errors.append(f"{label}: Node runtime hold wrongly selects {manager} {dep_type} {dep}")
    if cfg.get("vulnerabilityAlerts", {}).get("groupName", None) is not None:
        errors.append(f"{label}: vulnerability alerts must bypass groups")

for label, cfg in [("renovate.json", root_cfg), ("template/renovate.json.jinja", tmpl_on), ("template python disabled", tmpl_python_off), ("renovate/default.json", json.loads(pathlib.Path("renovate/default.json").read_text(encoding="utf-8")))]:
    if cfg is not None:
        check_lockfile_policy(label, cfg)

# Controls for the Docker group assertion: an isolated in-memory removal of the
# root Docker rule, and an override of its groupName, must each fail with
# exactly the Docker grouping diagnostic (one per specimen case) and nothing else.
docker_rules = [i for i, rule in enumerate(root_cfg.get("packageRules", []))
                if rule.get("matchDatasources") == ["docker"] and rule.get("groupName") == "Docker images"]
if len(docker_rules) != 1:
    errors.append(f"renovate.json: expected exactly one Docker images rule, found {len(docker_rules)}")
else:
    removed = copy.deepcopy(root_cfg)
    del removed["packageRules"][docker_rules[0]]
    overridden = copy.deepcopy(root_cfg)
    overridden["packageRules"][docker_rules[0]]["groupName"] = "Docker images override control"
    for control, mutant in (("removal", removed), ("groupName override", overridden)):
        before = len(errors)
        check_lockfile_policy("renovate.json", mutant)
        found = errors[before:]
        del errors[before:]
        expected = sorted(f"renovate.json: Docker image {package} {update} in .github/workflows/remote-bootstrap.yml resolves to " for package, update in DOCKER_GROUP_CASES)
        if sorted(e.split("resolves to ", 1)[0] + "resolves to " for e in found) != expected or not all(e.endswith("expected 'Docker images'") for e in found):
            errors.append(f"renovate.json: Docker group {control} control did not fail with only the Docker grouping diagnostic: {found!r}")

if errors:
    for e in errors:
        print(f"FAIL: {e}", file=sys.stderr)
    print(f"test-renovate-pins: {len(errors)} issue(s) found", file=sys.stderr)
    sys.exit(1)
print("renovate pins: every annotated shell pin is extractable and in scope")
print("renovate pins: every composite-action pin (both layers) is extractable and in scope")
print("renovate pins: root files and their template twins resolve to the same group")
print("renovate pins: rendered template rules route consumer pins to the right groups")
print("renovate pins: root Docker images group holds for every enabled update type, majors included; the Ubuntu LTS major hold stands; removal and override controls fail")
PY
