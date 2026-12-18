"""Select a stable shfmt release and prepare its verified pins in a scratch checkout."""

import hashlib
import json
import platform
import re
import subprocess
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.request import urlopen

SETUP = ".github/actions/setup/action.yml"
TEMPLATE = "template/.github/actions/setup/action.yml.jinja"
MACOS = ".github/workflows/macos-bash-compat.yml"
IMAGE = "images/devcontainer/versions.env"
PINS = (SETUP, TEMPLATE, MACOS, IMAGE)
VERSION = r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)"
ARCHES = ("amd64", "arm64")
TARGETS = tuple(f"{system}_{arch}" for system in ("linux", "darwin") for arch in ARCHES)


def shell_path(path):
    """Accept verbatim shell scripts, including Copier conditional filenames."""
    if any(part in ("skills", "agents") for part in Path(path).parts):
        return False
    if path.startswith("template/"):
        path = path.removesuffix("[% endif %]")
    return path.endswith((".sh", ".bash"))


def parts(version):
    if not re.fullmatch(VERSION, version):
        raise ValueError(f"invalid shfmt version: {version}")
    return tuple(map(int, version.split(".")))


def current_version():
    text = Path(SETUP).read_text(encoding="utf-8")
    version, = re.findall(r"^ *SHFMT_VERSION=(\S+) # pin-pair: shfmt$", text, re.M)
    parts(version)
    return version


def fetch(url):
    with urlopen(url, timeout=60) as response:
        return response.read()


def eligible(release, current, now):
    tag = release["tag_name"]
    if release["draft"] or release["prerelease"] or not re.fullmatch("v" + VERSION, tag):
        return False
    published = datetime.fromisoformat(release["published_at"].replace("Z", "+00:00"))
    return parts(tag[1:]) > parts(current) and published + timedelta(days=3) <= now


def select_release(current):
    """Scan all pages. A newer release may still be inside the age window."""
    now = datetime.now(timezone.utc)
    best = None
    page = 1
    while True:
        releases = json.loads(fetch(
            f"https://api.github.com/repos/mvdan/sh/releases?per_page=100&page={page}"
        ))
        for release in releases:
            if eligible(release, current, now):
                best = release
                current = release["tag_name"][1:]
        if len(releases) < 100:
            return best
        page += 1


def release_digests(release):
    """GitHub supplies SHA-256 per release asset. shfmt ships no checksum file."""
    digests = {}
    for target in TARGETS:
        name = f"shfmt_{release['tag_name']}_{target}"
        matches = [item for item in release["assets"] if item["name"] == name]
        if len(matches) != 1 or not re.fullmatch("sha256:[a-f0-9]{64}", matches[0].get("digest") or ""):
            raise ValueError(f"expected one SHA-256 for {name}")
        digests[target] = matches[0]["digest"].split(":")[1]
    return digests


def pin_texts(version, digests):
    """Compute the complete update from the original checkout before writing."""
    current = current_version()
    if parts(version) <= parts(current):
        raise ValueError("expected a newer shfmt version")
    result = {}
    for name in PINS:
        text = Path(name).read_text(encoding="utf-8")
        suffix = "" if name == IMAGE else " # pin-pair: shfmt"
        text, count = re.subn(r"^( *)SHFMT_VERSION=" + re.escape(current) + suffix + "$",
                              rf"\g<1>SHFMT_VERSION={version}{suffix}", text, flags=re.M)
        if count != 1:
            raise ValueError(f"missing, duplicate or inconsistent shfmt version in {name}")
        if name != IMAGE:
            system = "darwin" if name == MACOS else "linux"
            for arch in ARCHES:
                digest = digests[f"{system}_{arch}"]
                if not re.fullmatch("[a-f0-9]{64}", digest):
                    raise ValueError(f"invalid shfmt digest for {system}_{arch}")
                pattern = (rf"^( *shfmt_arch={arch}\n"
                           r" *# renovate: datasource=github-release-attachments depName=mvdan/sh digestVersion=v)"
                           + re.escape(current) + r"(\n *shfmt_sha256=)[a-f0-9]{64} # pin-pair: shfmt$")
                text, count = re.subn(pattern, rf"\g<1>{version}\g<2>{digest} # pin-pair: shfmt",
                                      text, flags=re.M)
                if count != 1:
                    raise ValueError(f"missing, duplicate or inconsistent {arch} shfmt pin in {name}")
        result[name] = text
    return result


def prepare_release(release, bindir):
    if not eligible(release, current_version(), datetime.now(timezone.utc)):
        raise ValueError("ineligible shfmt release")
    tag = release["tag_name"]
    version = tag[1:]
    digests = release_digests(release)
    updates = pin_texts(version, digests)
    machine = platform.machine()
    arch = {"x86_64": "amd64", "aarch64": "arm64"}.get(machine, machine)
    host = f"{platform.system().lower()}_{arch}"
    if host not in TARGETS:
        raise ValueError(f"unsupported shfmt host: {host}")

    # Construct canonical URLs independently of asset metadata. Never pass a
    # publication credential to a release download or an unverified executable.
    for target, digest in digests.items():
        data = fetch(f"https://github.com/mvdan/sh/releases/download/{tag}/shfmt_{tag}_{target}")
        if hashlib.sha256(data).hexdigest() != digest:
            raise ValueError(f"shfmt checksum mismatch for {target}")
        if target == host:
            binary = data

    bindir.mkdir(parents=True, exist_ok=True)
    executable = bindir.resolve() / "shfmt"
    with executable.open("xb") as output:
        output.write(binary)
    executable.chmod(0o755)
    if subprocess.check_output([str(executable), "--version"], encoding="ascii").strip() != tag:
        raise ValueError(f"verified shfmt did not report {tag}")
    for name, text in updates.items():
        Path(name).write_text(text, encoding="utf-8")
    return version
