"""Publish only a verified shfmt migration from a clean checkout of its base."""

import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

from shfmt_release import PINS, VERSION, current_version, eligible, fetch, pin_texts, release_digests, shell_path

PREFIX = "bot/update-shfmt-"
CI_APP_BOT_ID = 295644852  # evanharmon1-ci[bot]


def api(path, **data):
    command = ["gh", "api", f"repos/{os.environ['GITHUB_REPOSITORY']}/{path}"]
    if data:
        command.extend(["--method", "POST", "--input", "-"])
    return json.loads(subprocess.check_output(
        command, input=json.dumps(data) if data else None, encoding="utf-8"
    ))


def pulls(query):
    page = 1
    while True:
        rows = api(f"pulls?{query}&base=main&per_page=100&page={page}")
        for pr in rows:
            if (pr["base"]["ref"] == "main"
                    and (pr["head"]["repo"] or {}).get("full_name") == os.environ["GITHUB_REPOSITORY"]):
                yield pr
        if len(rows) < 100:
            return
        page += 1


def open_update():
    for pr in pulls("state=open"):
        ref = pr["head"]["ref"]
        if ref == "renovate/shfmt" or ref.startswith(PREFIX):
            print(f"Waiting for {pr['html_url']}")
            return True
    return False


def skipped(branch):
    owner = os.environ["GITHUB_REPOSITORY"].split("/")[0]
    return any(pr["head"]["ref"] == branch and pr["merged_at"] is None
               and (pr["user"] or {}).get("id") == CI_APP_BOT_ID
               for pr in pulls(f"state=closed&head={owner}:{branch}"))


def expected_pins(version):
    # The publishing job never runs the new binary. Reconstruct the only
    # permitted pin changes, including the workflow, from trusted base files.
    release = json.loads(fetch(f"https://api.github.com/repos/mvdan/sh/releases/tags/v{version}"))
    if release["tag_name"] != "v" + version or not eligible(release, current_version(), datetime.now(timezone.utc)):
        raise SystemExit("Ineligible shfmt release")
    return pin_texts(version, release_digests(release))


def entries(base, pins, formatting):
    records = subprocess.check_output(["git", "ls-tree", "-rz", base]).split(b"\0")
    modes = {}
    for record in records:
        if record:
            header, name = record.split(b"\t", 1)
            modes[os.fsdecode(name)] = header.split()[0].decode("ascii")

    for path in formatting:
        if not shell_path(path):
            raise SystemExit(f"Unexpected formatting path: {path}")

    def changes(files):
        result = []
        for path, text in files.items():
            if modes.get(path) not in ("100644", "100755") or not isinstance(text, str) or not text:
                raise SystemExit(f"Expected a tracked, regular file: {path}")
            if text.encode("utf-8") != Path(path).read_bytes():
                result.append({"path": path, "type": "blob", "mode": modes[path], "content": text})
        return result

    return changes(pins), changes(formatting)


def check_base(base):
    if api("git/ref/heads/main")["object"]["sha"] != base:
        raise SystemExit("main moved. Prepare the update again.")


def unpack(plan):
    base = os.environ["GITHUB_SHA"]
    version, pins, formatting = plan["version"], plan["pins"], plan["formatting"]
    if (plan["base"] != base or not re.fullmatch(VERSION, version)
            or set(pins) != set(PINS) or not isinstance(formatting, dict)):
        raise SystemExit("Invalid shfmt publication plan")
    return base, version, pins, formatting


def log_field(value):
    """Quote controls and neutralize both Actions command syntaxes, even mid-line."""
    limit = 240
    quoted = ascii(value[:limit]).replace("::", r"\x3a\x3a").replace("##[", r"\x23#[")
    return quoted[:limit] + "..." if len(quoted) > limit else quoted


def check_formatting(path, before, after):
    """Only accept layout changes the base parser can independently reconcile."""
    # Preserve line boundaries (including LINENO), the interpreter and all
    # non-layout bytes, except shfmt 3.15's explicit case separators.
    def layout(source):
        source = re.sub(rb"\besac;(?=[ \t]+(?:do\b|}))", b"esac", source)
        return re.sub(rb"[ \t]+", b"", source)

    def canonical(source):
        # Explicit dialect disables EditorConfig transformations such as
        # simplification. No proposal bytes are evaluated or used as arguments.
        try:
            return subprocess.run(["shfmt", "-ln", "bash"], input=source, stdout=subprocess.PIPE,
                                  stderr=subprocess.PIPE, check=True, timeout=30).stdout
        except OSError as error:
            raise SystemExit(f"shfmt cannot start ({type(error).__name__}) for {log_field(path)}") from None
        except (subprocess.TimeoutExpired, subprocess.CalledProcessError) as error:
            if isinstance(error, subprocess.TimeoutExpired):
                reason = f"timed out after {error.timeout}s"
            else:
                reason = f"exit {error.returncode}"
            detail = log_field(error.stderr) if error.stderr else "no stderr"
            raise SystemExit(f"shfmt {reason} for {log_field(path)}: {detail}") from None

    has_shebang = before.startswith(b"#!") or after.startswith(b"#!")
    if (b"\0" in after or b"\r" in after
            or (has_shebang and before.partition(b"\n")[0] != after.partition(b"\n")[0])
            or layout(before) != layout(after)
            or canonical(before) != canonical(after)):
        raise SystemExit(f"Unverified shfmt change: {log_field(path)}")


def validate(plan):
    base, _, pins, formatting = unpack(plan)
    _, changes = entries(base, pins, formatting)
    for change in changes:
        path = change["path"]
        check_formatting(path, Path(path).read_bytes(), change["content"].encode("utf-8"))


def publish(plan):
    base, version, pins, formatting = unpack(plan)
    branch = PREFIX + version
    if open_update() or skipped(branch):
        return
    if pins != expected_pins(version):
        raise SystemExit("Unexpected shfmt pin changes")
    pin_entries, format_entries = entries(base, pins, formatting)
    if len(pin_entries) != len(PINS):
        raise SystemExit("Incomplete shfmt pin changes")

    title = f"fix(deps): update shfmt to v{version}"
    check_base(base)
    tree = api(f"git/commits/{base}")["tree"]["sha"]
    commits = []
    for message, changes in [(title, pin_entries), (f"style: format shell scripts with shfmt v{version}", format_entries)]:
        if changes:
            tree = api("git/trees", base_tree=tree, tree=changes)["sha"]
            commits.append((message, tree))

    # Only the completed tip becomes visible. A retry may attach a draft to
    # the same chain after an interrupted run, but never changes a remote ref.
    ref = "refs/heads/" + branch
    existing = [r["object"]["sha"] for r in api(f"git/matching-refs/heads/{branch}") if r["ref"] == ref]
    if existing:
        tip, = existing
        sha = tip
        for _, tree in reversed(commits):
            commit = api(f"git/commits/{sha}")
            if commit["tree"]["sha"] != tree or len(commit["parents"]) != 1:
                raise SystemExit(f"Conflicting branch {branch}. Inspect before manual recovery.")
            sha = commit["parents"][0]["sha"]
        if sha != base:
            raise SystemExit(f"Stale branch {branch}. Inspect before manual recovery.")
    else:
        tip = base
        for message, tree in commits:
            tip = api("git/commits", message=message, tree=tree, parents=[tip])["sha"]
        check_base(base)
        api("git/refs", ref=ref, sha=tip)

    check_base(base)
    if api(f"git/ref/heads/{branch}")["object"]["sha"] != tip:
        raise SystemExit(f"{branch} moved before draft creation")
    pr = api("pulls", title=title, head=branch, base="main", draft=True,
             body=f"[shfmt v{version}](https://github.com/mvdan/sh/releases/tag/v{version})\n\n"
                  f"Verified commit `{tip}`. Review the pins first, then inspect the "
                  f"{len(format_entries)} reformatted files for behavior changes. "
                  "Reverify any subsequent edits before merging.")
    if not pr["draft"] or pr["head"]["sha"] != tip:
        raise SystemExit("Unexpected shfmt PR head or draft state")
    print(pr["html_url"])


def process(data, validate_only):
    digest = hashlib.sha256(data).hexdigest()
    if validate_only:
        validate(json.loads(data.decode("utf-8")))
        print(f"sha256={digest}")
    elif digest != os.environ.get("VALIDATED_SHA256"):
        raise SystemExit("Missing validation or changed shfmt proposal")
    else:
        publish(json.loads(data.decode("utf-8")))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--validate", action="store_true")
    parser.add_argument("proposal", type=Path)
    args = parser.parse_args()
    process(args.proposal.read_bytes(), args.validate)
