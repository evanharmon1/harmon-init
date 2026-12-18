"""Publish only a verified shfmt migration from a clean checkout of its base."""

from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import subprocess
import sys

from shfmt_release import PINS, VERSION, current_version, eligible, fetch, pin_texts, release_digests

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
        if (not path.endswith((".sh", ".bash"))
                or any(part in ("skills", "agents") for part in Path(path).parts)):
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


def publish(plan):
    base = os.environ["GITHUB_SHA"]
    version, pins, formatting = plan["version"], plan["pins"], plan["formatting"]
    if (plan["base"] != base or not re.fullmatch(VERSION, version)
            or set(pins) != set(PINS) or not isinstance(formatting, dict)):
        raise SystemExit("Invalid shfmt publication plan")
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


if __name__ == "__main__":
    publish(json.loads(Path(sys.argv[1]).read_text(encoding="utf-8")))
