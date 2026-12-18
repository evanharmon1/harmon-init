"""Prepare a signed Node runtime pin update without editing any other tool."""

import argparse
import json
import os
import re
import subprocess
import tempfile
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parents[1]
PINS = ROOT / "images/devcontainer/versions.env"
KEYRING = ROOT / "scripts/node-release-keys.kbx"
DIST = "https://nodejs.org/dist"
VERSION = r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)"
ARCHES = {"amd64": "x64", "arm64": "arm64"}


def fetch(path):
    with urlopen(f"{DIST}/{path}", timeout=30) as response:
        return response.read()


def parts(version):
    if not re.fullmatch(VERSION, version):
        raise ValueError("expected a stable Node version (X.Y.Z)")
    return tuple(map(int, version.split(".")))


def select_release(current, requested, releases, today):
    """The index supplies dates only. The manifest authenticates the pins."""
    installed = parts(current)
    if requested is not None and parts(requested)[0] != installed[0]:
        raise ValueError("a Node major upgrade requires a separate migration")
    eligible = []
    for release in releases:
        tag = release["version"]
        if not re.fullmatch("v" + VERSION, tag):
            continue
        version = tag[1:]
        candidate = parts(version)
        if candidate[0] != installed[0] or candidate <= installed:
            continue
        # Only a UTC date is published. Allow three full days after release day.
        if today > date.fromisoformat(release["date"]) + timedelta(days=3):
            eligible.append(version)
    if requested is not None:
        if requested not in eligible:
            raise ValueError("requested release is missing, too recent or not newer")
        return requested
    return max(eligible, key=parts, default=None)


def verified_manifest(version):
    with tempfile.TemporaryDirectory() as temp:
        manifest = Path(temp) / "SHASUMS256.txt"
        signature = manifest.with_suffix(".txt.sig")
        for path in (manifest, signature):
            path.write_bytes(fetch(f"v{version}/{path.name}"))
        # Use only the reviewed public keyring. Never consult the operator's keys.
        subprocess.run(
            ["gpgv", "--homedir", temp, "--keyring", str(KEYRING), str(signature), str(manifest)],
            check=True,
        )
        return manifest.read_text(encoding="ascii")


def digest(manifest, filename):
    entries = [fields for fields in map(str.split, manifest.splitlines()) if fields[-1:] == [filename]]
    if len(entries) != 1 or len(entries[0]) != 2 or not re.fullmatch("[0-9a-f]{64}", entries[0][0]):
        raise ValueError(f"expected one valid digest for {filename}")
    return entries[0][0]


def update(path, requested=None):
    original = path.read_text(encoding="utf-8")
    version_line, = re.findall(r"^NODE_VERSION=.*$", original, re.MULTILINE)
    current, = re.findall(r"^NODE_VERSION=(\S+) # pin-pair: node$", version_line)
    target = select_release(current, requested, json.loads(fetch("index.json")), datetime.now(timezone.utc).date())
    if not target:
        print(f"No eligible Node update from {current}")
        return

    manifest = verified_manifest(target)
    updated = re.sub(r"^NODE_VERSION=.*$", f"NODE_VERSION={target} # pin-pair: node", original, flags=re.MULTILINE)
    for arch, upstream in ARCHES.items():
        value = digest(manifest, f"node-v{target}-linux-{upstream}.tar.xz")
        name = f"node_{arch}_sha256"
        pattern = rf"^# verified-for: {re.escape(current)}\n{name}=[0-9a-f]{{64}} # pin-pair: node$"
        replacement = f"# verified-for: {target}\n{name}={value} # pin-pair: node"
        updated, count = re.subn(pattern, replacement, updated, flags=re.MULTILINE)
        if count != 1:
            raise ValueError(f"expected one marked {name} pin for {current}")

    with tempfile.TemporaryDirectory(dir=path.parent) as temp:
        staged = Path(temp) / path.name
        staged.write_text(updated, encoding="utf-8")
        staged.chmod(path.stat().st_mode & 0o777)
        os.replace(staged, path)
    print(f"Updated Node {current} to {target}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    choice = parser.add_mutually_exclusive_group(required=True)
    choice.add_argument("--latest", action="store_true")
    choice.add_argument("--version", metavar="X.Y.Z")
    update(PINS, parser.parse_args().version)
