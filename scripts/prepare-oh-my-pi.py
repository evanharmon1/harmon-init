"""Verify a stable oh-my-pi release, then ask before changing the shared image pins."""

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
from datetime import datetime, timedelta, timezone
from pathlib import Path

DOCKERFILE = Path(__file__).resolve().parents[1] / "images/devcontainer/Dockerfile"
REPO = "can1357/oh-my-pi"
WORKFLOW = f"{REPO}/.github/workflows/ci.yml"
MANIFEST = "SHA256SUMS.txt"
SIGNER = "Stencil Labs, Inc."
VERSION = r"(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*)){2}"
# Docker architecture -> release asset and ELF e_machine.
BINARIES = {"AMD64": ("omp-linux-x64", 62), "ARM64": ("omp-linux-arm64", 183)}


def run(*args):
    try:
        return subprocess.check_output(
            args, text=True, stdin=subprocess.DEVNULL, timeout=900,
            env={**os.environ, "GH_HOST": "github.com"},
        )
    except subprocess.TimeoutExpired as error:
        raise ValueError(f"{' '.join(args[:2])} timed out after 15 minutes") from error


def tag_commit(tag):
    commit = run("gh", "api", f"repos/{REPO}/commits/refs/tags/{tag}", "--jq", ".sha").strip()
    if not re.fullmatch("[0-9a-f]{40}", commit):
        raise ValueError("expected a full tag commit")
    return commit


def verify_manifest(directory, commit):
    manifest = directory / MANIFEST
    run("gh", "attestation", "verify", manifest, "--repo", REPO,
        "--source-digest", commit, "--signer-workflow", WORKFLOW)
    # OpenSSL defaults to S/MIME. Keep chain verification and require the
    # actual CMS signer to have the expected identity and code signing EKU.
    signer = directory / "signer.pem"
    run("openssl", "cms", "-verify", "-binary", "-inform", "DER",
        "-in", directory / (MANIFEST + ".p7s"), "-content", manifest,
        "-purpose", "any", "-signer", signer, "-out", os.devnull)
    if signer.read_bytes().count(b"-----BEGIN CERTIFICATE-----") != 1:
        raise ValueError("expected one manifest signer")
    # Use -text for compatibility with macOS LibreSSL, which lacks -ext.
    details = run("openssl", "x509", "-in", signer, "-noout", "-subject",
                  "-nameopt", "multiline", "-text")
    subject, _, certificate = details.partition("\nCertificate:")
    organizations = re.findall(r"^ +organizationName += (.*)$", subject, re.MULTILINE)

    def permits(extension, usage):
        entries = re.findall(rf"^ +X509v3 {extension}: *(?:critical)? *\n +(.*)$", certificate, re.MULTILINE)
        return len(entries) == 1 and usage in entries[0].split(", ")

    if (organizations != [SIGNER] or not permits("Extended Key Usage", "Code Signing")
            or not permits("Key Usage", "Digital Signature")):
        raise ValueError(f"expected a code signing certificate for {SIGNER}")
    return manifest.read_text(encoding="ascii").splitlines()


def verify_binary(path, machine, manifest, assets):
    asset, = [a for a in assets if a["name"] == path.name]
    with path.open("rb") as binary:
        header = binary.read(64)
        if (len(header) != 64 or header[:7] != b"\x7fELF\x02\x01\x01"
                or int.from_bytes(header[18:20], "little") != machine):
            raise ValueError(f"wrong ELF architecture for {path.name}")
        digest = hashlib.sha256(header)
        for chunk in iter(lambda: binary.read(1024 * 1024), b""):
            digest.update(chunk)
        if binary.tell() != asset["size"]:
            raise ValueError(f"wrong size for {path.name}")
    sha = digest.hexdigest()
    rows = [line.split() for line in manifest if line.split()[-1:] == [path.name]]
    if rows != [[sha, path.name]] or asset["digest"] != f"sha256:{sha}":
        raise ValueError(f"SHA-256 mismatch or ambiguous manifest entry for {path.name}")
    return sha


def release_metadata(tag):
    release = json.loads(run("gh", "api", f"repos/{REPO}/releases/tags/{tag}"))
    if release["tag_name"] != tag or release["draft"] or release["prerelease"]:
        raise ValueError("expected the requested stable release")
    published = datetime.fromisoformat(release["published_at"].replace("Z", "+00:00"))
    if datetime.now(timezone.utc) - published < timedelta(days=3):
        raise ValueError("wait for the three-day minimum release age")
    names = {MANIFEST, MANIFEST + ".p7s", *(name for name, _ in BINARIES.values())}
    assets = [a for a in release["assets"] if a["name"] in names]
    if len(assets) != len(names) or {a["name"] for a in assets} != names:
        raise ValueError("missing or duplicate release assets")
    for asset in assets:
        # Reject unexpectedly large uploads before invoking gh release download.
        limit = 8 if asset["name"].startswith(MANIFEST) else 1024
        if not 0 < asset["size"] <= limit * 1024 * 1024:
            raise ValueError(f"unexpected advertised size for {asset['name']} (limit {limit} MiB)")
    return sorted(({k: a[k] for k in ("name", "id", "size", "digest")} for a in assets),
                  key=lambda asset: asset["name"])


def verify_release(version):
    tag = f"v{version}"
    assets = release_metadata(tag)
    commit = tag_commit(tag)
    print(f"Review the release notes: https://github.com/{REPO}/releases/tag/{tag}")
    print(f"Source commit: {commit}")
    with tempfile.TemporaryDirectory() as temp:
        directory = Path(temp)
        download = ("gh", "release", "download", tag, "--repo", REPO, "--dir", temp)
        run(*download, "-p", MANIFEST, "-p", MANIFEST + ".p7s")
        manifest = verify_manifest(directory, commit)
        print(f"Verified {MANIFEST} against {WORKFLOW} at that commit and {SIGNER} code signature.")
        pins = {}
        for arch, (name, machine) in BINARIES.items():
            print(f"Downloading {name} …", flush=True)
            run(*download, "-p", name)
            pins[arch] = verify_binary(directory / name, machine, manifest, assets)
            print(f"Verified Linux {arch} SHA-256: {pins[arch]}")
        return pins, commit, assets


def prepare(path, version):
    if not sys.stdin.isatty() or not sys.stdout.isatty():
        raise ValueError("interactive terminal required for review")
    original = path.read_bytes()
    lines = original.decode("utf-8").split("\n")

    def pin(name, pattern):
        indexes = [i for i, line in enumerate(lines) if line.startswith(f"ARG OH_MY_PI_{name}=")]
        if len(indexes) != 1 or not re.fullmatch(pattern, lines[indexes[0]].split("=", 1)[1]):
            raise ValueError(f"expected one valid OH_MY_PI_{name} pin")
        return indexes[0]

    index = pin("VERSION", VERSION)
    current = lines[index].split("=", 1)[1]
    if not re.fullmatch(VERSION, version) or tuple(map(int, version.split("."))) <= tuple(map(int, current.split("."))):
        raise ValueError(f"expected a stable X.Y.Z newer than {current}")
    hashes = {arch: pin(f"SHA256_{arch}", "[0-9a-f]{64}") for arch in BINARIES}
    marker = hashes["AMD64"] - 1
    if marker < 0 or lines[marker] != f"# verified-for: {current}":
        raise ValueError("start from the verified Dockerfile on the base branch")

    print(f"Proposed oh-my-pi update: {current} → {version}")
    pins, commit, assets = verify_release(version)
    approval = f"approve {version}"
    if input(f"After reviewing the notes and both hashes, type '{approval}' to update {path}: ") != approval:
        raise ValueError("approval declined")
    if release_metadata(f"v{version}") != assets:
        raise ValueError("release assets changed during review")
    if tag_commit(f"v{version}") != commit:
        raise ValueError("release tag moved during review")

    lines[index] = f"ARG OH_MY_PI_VERSION={version}"
    lines[marker] = f"# verified-for: {version}"
    for arch, position in hashes.items():
        lines[position] = f"ARG OH_MY_PI_SHA256_{arch}={pins[arch]}"
    with tempfile.TemporaryDirectory(dir=path.parent) as temp:
        staged = Path(temp) / path.name
        staged.write_bytes("\n".join(lines).encode("utf-8"))
        staged.chmod(path.stat().st_mode & 0o777)
        if path.is_symlink() or path.read_bytes() != original:
            raise ValueError("Dockerfile changed during review or is a symlink")
        os.replace(staged, path)
    print("Updated both pins. Review the diff and run task lint:oh-my-pi-pin.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version", metavar="X.Y.Z")
    try:
        prepare(DOCKERFILE, parser.parse_args().version)
    except (EOFError, KeyError, KeyboardInterrupt, OSError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(f"oh-my-pi preparation stopped: {error}")
