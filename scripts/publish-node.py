"""Publish the prepared Node pins from the scheduled main checkout."""

import json
import os
import re
import subprocess
from pathlib import Path

PINS = Path("images/devcontainer/versions.env")
PREFIX = "bot/update-node-"


def api(path, **data):
    command = ["gh", "api", f"repos/{os.environ['GITHUB_REPOSITORY']}/{path}"]
    if data:
        command.extend(["--method", "POST", "--input", "-"])
    return json.loads(subprocess.check_output(
        command, input=json.dumps(data) if data else None, encoding="utf-8"
    ))


def publish():
    base = os.environ["GITHUB_SHA"]
    content = PINS.read_text(encoding="utf-8")
    if content == subprocess.check_output(["git", "show", f"{base}:{PINS}"], encoding="utf-8"):
        return
    versions = re.findall(r"^NODE_VERSION=(\d+\.\d+\.\d+) ", content, re.M)
    if len(versions) != 1:
        raise SystemExit(f"Expected exactly one Node runtime pin in {PINS}")
    version = versions[0]
    branch = PREFIX + version
    renovate = "renovate/node-" + version.split(".")[0] + ".x"
    title = f"chore(deps): update Node to v{version}"
    # Ignore fork branches masquerading as a local update. During migration
    # also wait for any outstanding Renovate Node runtime PR.
    page = 1
    while True:
        pulls = api(f"pulls?state=open&base=main&per_page=100&page={page}")
        for pr in pulls:
            head = pr["head"]
            if (head["repo"] or {}).get("full_name") != os.environ["GITHUB_REPOSITORY"]:
                continue
            if head["ref"].startswith(PREFIX) or head["ref"] == renovate:
                print(f"Waiting for {pr['html_url']}")
                return
        if len(pulls) < 100:
            break
        page += 1

    # A maintainer closing this version's PR is a decision to skip it.
    owner = os.environ["GITHUB_REPOSITORY"].split("/")[0]
    if api(f"pulls?state=closed&head={owner}:{branch}&per_page=1"):
        print(f"Already considered {branch}")
        return

    if api("git/ref/heads/main")["object"]["sha"] != base:
        raise SystemExit("main moved during preparation, retry on the next schedule")

    # Only publish this file. Never update an existing branch. If PR creation
    # failed after ref creation, resume only with the exact expected tree.
    parent = api(f"git/commits/{base}")
    tree = api("git/trees", base_tree=parent["tree"]["sha"], tree=[
        {"path": str(PINS), "mode": "100644", "type": "blob", "content": content}
    ])["sha"]
    ref = "refs/heads/" + branch
    existing = [r["object"]["sha"] for r in api(f"git/matching-refs/heads/{branch}")
                if r["ref"] == ref]
    if existing:
        sha, = existing
        commit = api(f"git/commits/{sha}")
        if commit["tree"]["sha"] != tree or [p["sha"] for p in commit["parents"]] != [base]:
            raise SystemExit(
                f"Unexpected history on {branch}. Inspect the existing branch and its parent "
                "before any manual recovery. See Signed Node updates in "
                "docs/architecture/remote-environments.md."
            )
    else:
        sha = api("git/commits", message=title, tree=tree, parents=[base])["sha"]
        api("git/refs", ref=ref, sha=sha)
    pr = api("pulls", title=title, head=branch, base="main", draft=True,
             body=f"The updater verified the Node {version} Linux checksums only for commit `{sha}` "
                  "against the "
                  f"[signed release manifest](https://nodejs.org/dist/v{version}/SHASUMS256.txt). "
                  "Compare the current PR head with that commit before relying on this verification. "
                  "A different head requires independent verification.")
    if not pr["draft"] or pr["head"]["sha"] != sha:
        raise SystemExit("Unexpected Node PR head or draft state")
    print(pr["html_url"])


if __name__ == "__main__":
    publish()
