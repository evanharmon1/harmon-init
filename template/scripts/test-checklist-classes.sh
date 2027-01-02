#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
python3 - "$ROOT" <<'PY'
import json
import re
import sys
import tempfile
from pathlib import Path

root = Path(sys.argv[1])
classes = {
    "agent-apply",
    "agent-apply-with-fleet-approval",
    "human-only",
    "unknown-when-unprivileged",
}
catalog_path = root / "checklist-classes.json"
catalog = json.loads(catalog_path.read_text())
assert catalog.get("schema_version") == 1, "unsupported checklist catalog schema"
assert set(catalog.get("classes", [])) == classes, "catalog class vocabulary differs"
entries = catalog.get("entries")
assert isinstance(entries, list) and entries, "catalog entries must be a non-empty array"
by_source = {}
ids = set()
def safe_probe(probe):
    return bool(re.match(r"^(Read|Inspect)\b", probe)) and not re.search(
        r"(?:[;`$|&<>]|\b(?:task\s+(?:setup|install|fix|sync|release|verify)\b|(?:POST|PATCH|PUT|DELETE)\b|(?:install|delete|create|modify|update|write|remove|enable|disable|execute|run|set|edit|apply|push|exec|mutate)\b|(?:curl|wget|python|python3|node|perl|touch|rm|mv|cp|chmod|chown|tee)\s|git\s+(?:add|commit|push|reset|clean|checkout|switch|merge|rebase)\b)|-X\s*(?:POST|PATCH|PUT|DELETE))",
        probe, re.I)

for entry in entries:
    required = {"id", "source", "section", "label", "class", "probe", "write_task"}
    assert required <= entry.keys(), f"catalog entry lacks fields: {entry}"
    assert isinstance(entry["id"], str) and entry["id"], "entry id must be non-empty"
    assert entry["id"] not in ids, f"duplicate catalog id: {entry['id']}"
    ids.add(entry["id"])
    assert entry["source"] in {"template", "root"}, f"invalid source for {entry['id']}"
    assert entry["class"] in classes, f"invalid class for {entry['id']}"
    probe = entry["probe"]
    if probe is None:
        assert entry["class"] == "human-only", f"missing probe for {entry['id']}"
    else:
        assert isinstance(probe, str) and probe.strip(), f"missing probe for {entry['id']}"
        assert safe_probe(probe), f"potentially mutating probe for {entry['id']}"
    assert entry["write_task"] is None or re.fullmatch(r"task [\w:-]+", entry["write_task"]), f"invalid write task for {entry['id']}"
    by_source.setdefault(entry["source"], {})[entry["id"]] = entry

# The live-ruleset required-checks item is the one fleet-approval write of
# task setup:ruleset. The import stays human-only: its probe is ruleset
# presence, and setup:ruleset refuses until the named ruleset is live, so a
# write scheduled there would always refuse. The approval-condition item stays
# human-only too: setup:ruleset touches only required_status_checks.
RULESET_WRITE = "task setup:ruleset"
ruleset_writers = {e["id"] for e in entries if e["write_task"] == RULESET_WRITE}
assert ruleset_writers and ruleset_writers == {
    e["id"] for e in entries if "-add-closing-keywords-to-the-live-bra-" in e["id"]
}, f"task setup:ruleset writers differ from the live-ruleset required-checks items: {sorted(ruleset_writers)}"
for entry in entries:
    if entry["write_task"] == RULESET_WRITE:
        assert entry["class"] == "agent-apply-with-fleet-approval", f"{entry['id']}: setup:ruleset is a fleet-approval write"
    if re.search(r"-(import-the-branch-ruleset|enable-unattributed-changes-approval)-", entry["id"]):
        assert entry["class"] == "human-only" and entry["write_task"] is None, f"{entry['id']}: must stay human-only with no write"
presence = [e for e in entries if "-import-the-branch-ruleset-" in e["id"]]
assert presence and all(e["write_task"] != RULESET_WRITE for e in presence), "a ruleset-presence item names task setup:ruleset"

def check_noninteractive(path, text):
    """Every setup:ruleset item states the parent's non-interactive form."""
    lines = text.splitlines()
    for index, line in enumerate(lines):
        match = re.search(r"<!-- reconcile-id: ([a-z0-9-]+) -->", line)
        if not (match and match.group(1) in ruleset_writers and line.startswith("- [")):
            continue
        block = [line]
        for more in lines[index + 1:]:
            if not more.startswith(" "):
                break
            block.append(more)
        assert "`task setup:ruleset -- --yes`" in " ".join(" ".join(block).split()), f"{path}:{index + 1}: non-interactive write form not stated"

def is_item(line):
    return re.match(r"^- \[[ xX]\]", line) is not None

REPO_OWNED_MARKER = "<!-- repo-owned -->"
REPO_OWNED_RE = re.compile(r"<!--\s*repo-owned\s*-->")
RECONCILE_ID_MARKER_RE = re.compile(r"<!--\s*reconcile-id:")
STANDALONE_INDEX_RE = re.compile(r"<!-- reconcile-id: ([a-z0-9-]+) -->")
NON_CANONICAL_ITEM_RE = re.compile(r"^\s*[-*+]\s+\[[ xX]\]")


def validate(path, source, subset=False):
    text = path.read_text()
    rows = [line for line in text.splitlines() if is_item(line)]
    assert rows, f"{path}: no checklist items found"
    expected = by_source[source]
    found = set()
    section = None
    for line_no, line in enumerate(text.splitlines(), 1):
        heading = re.match(r"^## (.+?)\s*$", line)
        if heading:
            section = heading.group(1)
        assert not REPO_OWNED_RE.fullmatch(line.strip()), f"{path}:{line_no}: standalone repo-owned marker is invalid"
        indexed = STANDALONE_INDEX_RE.fullmatch(line)
        if indexed:
            item_id = indexed.group(1)
            assert item_id in expected, f"{path}:{line_no}: unknown status index id"
            assert item_id not in found, f"{path}:{line_no}: duplicate status index id"
            assert section == expected[item_id]["section"], f"{path}:{line_no}: status index section differs"
            found.add(item_id)
            continue
        has_reconcile_id = bool(RECONCILE_ID_MARKER_RE.search(line))
        repo_owned_matches = REPO_OWNED_RE.findall(line)
        if not is_item(line):
            if NON_CANONICAL_ITEM_RE.match(line):
                if repo_owned_matches and has_reconcile_id:
                    raise AssertionError(f"{path}:{line_no}: non-canonical checkbox line cannot combine repo-owned and reconcile-id")
                if repo_owned_matches:
                    raise AssertionError(f"{path}:{line_no}: non-canonical repo-owned checkbox line is invalid")
                if has_reconcile_id:
                    raise AssertionError(f"{path}:{line_no}: non-canonical checkbox line with reconcile-id is invalid")
                continue
            if has_reconcile_id:
                raise AssertionError(f"{path}:{line_no}: non-canonical reconcile-id marker outside status index or cataloged checkbox")
            # Ignore inline code spans so checklist documentation prose can quote the marker.
            if REPO_OWNED_RE.search(re.sub(r"`[^`]*`", "", line)):
                raise AssertionError(f"{path}:{line_no}: non-canonical repo-owned marker outside subset checkbox")
            continue
        if repo_owned_matches:
            if has_reconcile_id:
                raise AssertionError(f"{path}:{line_no}: checklist item cannot combine repo-owned and reconcile-id")
            assert subset, f"{path}:{line_no}: repo-owned checklist items are not allowed in root/template catalogs"
            assert len(repo_owned_matches) == 1, f"{path}:{line_no}: duplicate repo-owned marker"
            assert repo_owned_matches[0] == REPO_OWNED_MARKER, f"{path}:{line_no}: non-canonical repo-owned marker spelling"
            remainder = re.sub(r"^- \[[ xX]\]", "", line, count=1).replace(REPO_OWNED_MARKER, "", 1).strip()
            assert remainder, f"{path}:{line_no}: repo-owned checklist item is empty"
            continue
        match = re.search(r"<!-- reconcile-id: ([a-z0-9-]+) -->", line)
        assert match, f"{path}:{line_no}: checklist item has no catalog id"
        assert len(RECONCILE_ID_MARKER_RE.findall(line)) == 1, f"{path}:{line_no}: duplicate reconcile-id marker"
        item_id = match.group(1)
        assert item_id in expected, f"{path}:{line_no}: no matching catalog entry for {item_id}"
        assert item_id not in found, f"{path}:{line_no}: duplicate item id {item_id}"
        found.add(item_id)
        entry = expected[item_id]
        assert section == entry["section"], f"{path}:{line_no}: section differs from catalog"
        label = entry["label"]
        if subset:
            label = re.split(r"\[\[|\[%", label, maxsplit=1)[0].rstrip()
        assert label and line[match.end():].strip().startswith(label), f"{path}:{line_no}: label differs from catalog"
        item_class = re.findall(r"\[(agent-apply(?:-with-fleet-approval)?|human-only|unknown-when-unprivileged)\]", line)
        assert item_class == [entry["class"]], f"{path}:{line_no}: missing, invalid, or multiple class tags"
        probe = entry["probe"]
        expected_probe = f"Probe: {probe}" if probe is not None else "Probe: none."
        assert expected_probe in line, f"{path}:{line_no}: probe missing or differs from catalog"
        write = entry["write_task"]
        expected_write = f"Write: `{write}`." if write else "Write: none."
        assert expected_write in line, f"{path}:{line_no}: write task missing or differs from catalog"
    assert subset or found == set(expected), f"{path}: catalog/document item mismatch; missing={sorted(set(expected)-found)}, extra={sorted(found-set(expected))}"
    check_noninteractive(path, text)

template = root / "template/docs/CHECKLIST.md.jinja"
if template.exists():
    validate(root / "docs/CHECKLIST.md", "root")
    validate(template, "template")
    assert (root / "template/checklist-classes.json").read_bytes() == catalog_path.read_bytes(), "template catalog is not a verbatim twin"
else:
    validate(root / "docs/CHECKLIST.md", "template", subset=True)
# Exercise the same validator with realistic single-item fixtures.
source = "root" if template.exists() else "template"
original = (root / "docs/CHECKLIST.md").read_text().splitlines()
line = next(
    (
        doc_line
        for doc_line in original
        if is_item(doc_line) and re.search(r"<!-- reconcile-id: ([a-z0-9-]+) -->", doc_line)
    ),
    None,
)
assert line is not None, f"{root / 'docs/CHECKLIST.md'}: no cataloged checklist item found"
item_id = re.search(r"<!-- reconcile-id: ([a-z0-9-]+) -->", line).group(1)
entry = by_source[source][item_id]
with tempfile.TemporaryDirectory(prefix="checklist-classes-") as tmp:
    fixture = Path(tmp) / "CHECKLIST.md"
    checked_lines = []
    for doc_line in original:
        if is_item(doc_line):
            mark = "x" if len(checked_lines) % 2 else "X"
            doc_line = re.sub(r"^- \[[ xX]\]", f"- [{mark}]", doc_line, count=1)
        checked_lines.append(doc_line)
    fixture.write_text("\n".join(checked_lines) + "\n")
    validate(fixture, source, subset=True)
    def check(test_line, section):
        fixture.write_text("## " + section + "\n\n" + test_line + "\n")
        validate(fixture, source, subset=True)
    def assert_fails(content, expected_substr, desc, subset_mode=True):
        fixture.write_text(content)
        try:
            validate(fixture, source, subset=subset_mode)
        except AssertionError as exc:
            assert expected_substr in str(exc), f"{desc}: expected {expected_substr!r} in {str(exc)!r}"
        else:
            raise AssertionError(f"{desc} passed")
    check(line, entry["section"])
    for mark in (" ", "x", "X"):
        checked = re.sub(r"^- \[[ xX]\]", f"- [{mark}]", line, count=1)
        check(checked, entry["section"])
        assert_fails(
            "## " + entry["section"] + "\n\n" + checked.replace("[" + entry["class"] + "]", "[invalid]", 1) + "\n",
            "missing, invalid, or multiple class tags",
            f"checked item ({mark}) with invalid class",
        )
    for repo_line in [
        "- [ ] <!-- repo-owned --> Enable Cloudflare Terraform state",
        "- [x] <!-- repo-owned --> Sync changelog entries",
        "- [X] <!-- repo-owned --> Confirm launch checklist",
        "- [ ] Enable repo-local automation <!-- repo-owned -->",
    ]:
        check(repo_line, "6. Repo-specific setup")
    fixture.write_text(
        "## " + entry["section"] + "\n\n"
        "- [ ] <!-- repo-owned --> Repo-owned item before cataloged items\n\n"
        + line + "\n\n"
        "## 6. Repo-specific setup\n\n"
        "- [ ] <!-- repo-owned --> Enable Cloudflare Terraform state\n"
    )
    validate(fixture, source, subset=True)
    for test_line, section, expected_err in [
        (line.replace("[" + entry["class"] + "]", "[invalid]", 1), entry["section"], "missing, invalid, or multiple class tags"),
        (line.replace(entry["label"].split("[%")[0].strip(), "wrong label", 1), entry["section"], "label differs from catalog"),
        (line, "wrong section", "section differs from catalog"),
        (line.replace(entry["probe"], "", 1), entry["section"], "probe missing or differs from catalog"),
        (line + " <!-- repo-owned -->", entry["section"], "cannot combine repo-owned and reconcile-id"),
        (line + " <!--repo-owned-->", entry["section"], "cannot combine repo-owned and reconcile-id"),
        ("- [ ] <!-- repo-owned --> " + re.sub(r"^- \[[ xX]\]\s*", "", line, count=1), entry["section"], "cannot combine repo-owned and reconcile-id"),
        ("- [ ] <!-- repo-owned --> <!-- reconcile-id: repo-custom-001 --> Local item", entry["section"], "cannot combine repo-owned and reconcile-id"),
        ("- [ ] Unmarked repo item", entry["section"], "checklist item has no catalog id"),
        ("- [ ] <!-- repo-owned -->", entry["section"], "repo-owned checklist item is empty"),
        ("- [ ] <!-- repo-owned --> <!-- repo-owned --> Duplicate marker", entry["section"], "duplicate repo-owned marker"),
        ("- [ ] <!-- repo-owned --> <!--repo-owned--> Mixed duplicate marker", entry["section"], "duplicate repo-owned marker"),
        ("- [ ] <!--repo-owned--> Tight marker", entry["section"], "non-canonical repo-owned marker spelling"),
        (line + " <!-- reconcile-id: extra-001 -->", entry["section"], "duplicate reconcile-id marker"),
    ]:
        assert_fails(
            "## " + section + "\n\n" + test_line + "\n",
            expected_err,
            f"invalid checklist fixture: {test_line}",
        )
    # Include a valid cataloged checkbox alongside each non-canonical row so
    # validate() reaches marker rejection instead of failing 'assert rows'.
    for bad_line, expected_err in [
        ("  - [ ] <!-- repo-owned --> Indented repo item", "non-canonical repo-owned checkbox line is invalid"),
        ("  - [ ] <!-- repo-owned --> <!-- reconcile-id: repo-custom-001 --> Indented mixed item", "non-canonical checkbox line cannot combine repo-owned and reconcile-id"),
        ("  - [ ] <!-- reconcile-id: repo-custom-001 --> Indented reconcile-id item", "non-canonical checkbox line with reconcile-id is invalid"),
        ("  * [ ] <!-- repo-owned --> Indented star repo item", "non-canonical repo-owned checkbox line is invalid"),
        ("* [ ] <!-- repo-owned --> Column-0 star repo item", "non-canonical repo-owned checkbox line is invalid"),
        ("  - [ ] <!--repo-owned--> Tight indented marker", "non-canonical repo-owned checkbox line is invalid"),
        ("      extra <!--repo-owned-->", "non-canonical repo-owned marker outside subset checkbox"),
        (f"  <!-- reconcile-id: {item_id} -->", "non-canonical reconcile-id marker outside status index or cataloged checkbox"),
        ("<!-- reconcile-id: repo-custom-001 --> trailing", "non-canonical reconcile-id marker outside status index or cataloged checkbox"),
        ("<!--reconcile-id: repo-custom-001-->", "non-canonical reconcile-id marker outside status index or cataloged checkbox"),
    ]:
        assert_fails(
            "## " + entry["section"] + "\n\n" + line + "\n" + bad_line + "\n",
            expected_err,
            f"non-canonical fixture: {bad_line}",
        )
    assert_fails(
        "## " + entry["section"] + "\n\n"
        + line + "\n\n"
        "- [ ] <!-- repo-owned --> Enable Cloudflare Terraform state\n"
        "      <!-- reconcile-id: repo-custom-001 -->\n",
        "non-canonical reconcile-id marker outside status index or cataloged checkbox",
        "repo-owned item with indented reconcile-id continuation line",
    )
    assert_fails(
        "## " + entry["section"] + "\n\n<!-- repo-owned -->\n" + line + "\n",
        "standalone repo-owned marker is invalid",
        "standalone repo-owned marker",
    )
    # Root/template full-catalog mode must reject repo-owned items. Strip any
    # valid repo-owned items present in a generated repo's checklist so each
    # fixture exercises its own appended defect rather than stopping early.
    catalog_base = [doc_line for doc_line in original if not (is_item(doc_line) and REPO_OWNED_RE.search(doc_line))]
    for bad_catalog, expected_err in [
        ("\n".join(catalog_base) + "\n- [ ] <!-- repo-owned --> Disallowed in catalog\n", "repo-owned checklist items are not allowed in root/template catalogs"),
        ("\n".join(catalog_base) + "\n  - [ ] <!-- repo-owned --> Disallowed indented in catalog\n", "non-canonical repo-owned checkbox line is invalid"),
        ("\n".join(catalog_base) + "\n  - [ ] <!-- repo-owned --> <!-- reconcile-id: repo-custom-001 --> Disallowed mixed indented in catalog\n", "non-canonical checkbox line cannot combine repo-owned and reconcile-id"),
        ("\n".join(catalog_base) + "\n      <!-- reconcile-id: repo-custom-001 -->\n", "non-canonical reconcile-id marker outside status index or cataloged checkbox"),
        ("\n".join(
            (doc_line + " <!-- repo-owned -->") if doc_line == line else doc_line
            for doc_line in catalog_base
        ) + "\n", "cannot combine repo-owned and reconcile-id"),
        ("\n".join(
            (doc_line + " <!--repo-owned-->") if doc_line == line else doc_line
            for doc_line in catalog_base
        ) + "\n", "cannot combine repo-owned and reconcile-id"),
    ]:
        assert_fails(bad_catalog, expected_err, "invalid full-catalog fixture", subset_mode=False)
ruleset_lines = [line for line in original if is_item(line) and any(
    "reconcile-id: " + item + " " in line for item in ruleset_writers)]
if ruleset_lines:
    try:
        check_noninteractive("fixture", ruleset_lines[0] + "\n      Run `task setup:ruleset`.\n")
    except AssertionError:
        pass
    else:
        raise AssertionError("setup:ruleset item without the non-interactive form passed")
for probe in ("Read state; gh api -X POST /repos/x", "Read state with task setup:github", "Read state with curl -XPOST example"):
    assert not safe_probe(probe), f"mutating probe accepted: {probe}"
print("checklist classes: catalog, checklist metadata, and negative fixtures valid")
PY
