"""Build a shfmt migration from HEAD in a disposable clone. Never publish here."""

import argparse
import json
import os
from pathlib import Path
import runpy
import subprocess
import tempfile

from shfmt_release import PINS, current_version, prepare_release, select_release


def git(*args):
    return subprocess.check_output(["git", *args])


def diff():
    return git("diff", "--no-ext-diff", "--no-textconv", "--binary", "HEAD", "--")


def migration(base, release, bindir):
    version = prepare_release(release, bindir)
    pins = {name: Path(name).read_text(encoding="utf-8") for name in PINS}
    # The repository wrapper understands template paths and skill ownership.
    # Only the scratch clone ever sees the proposed formatter on PATH.
    env = dict(os.environ, PATH=f"{bindir}{os.pathsep}{os.environ['PATH']}", PIN_PAIRS_BASE=base)
    command = ["./scripts/format-shell.sh"]
    subprocess.run(command, env=env, check=True)
    patch = diff()
    subprocess.run(command, env=env, check=True)
    if diff() != patch:
        raise SystemExit("Second shfmt pass changed the migration")
    paths = {os.fsdecode(p) for p in git("diff", "--name-only", "-z", "HEAD").split(b"\0") if p}
    if not set(pins) <= paths or any(Path(p).read_bytes() != pins[p].encode() for p in pins):
        raise SystemExit("Incomplete or modified shfmt pins")
    formatting = {}
    for path in sorted(paths - set(pins)):
        file = Path(path)
        if (file.suffix not in (".sh", ".bash") or file.is_symlink()
                or any(part in ("skills", "agents") for part in file.parts)):
            raise SystemExit(f"Unexpected migration path: {path}")
        formatting[path] = file.read_bytes().decode("utf-8")
    print(f"shfmt {version}: {len(pins)} pin files, {len(formatting)} formatted files", flush=True)
    print(patch.decode("utf-8"), flush=True)
    return dict(base=base, version=version, pins=pins, formatting=formatting), patch, env


def prepare(output=None, verify=False):
    base = git("rev-parse", "HEAD").decode().strip()
    if output:
        if os.environ["GITHUB_SHA"] != base or output.exists():
            raise SystemExit("Expected a fresh output path and the workflow checkout")
        publisher = runpy.run_path(str(Path(__file__).with_name("publish-shfmt.py")))
        if publisher["open_update"]():
            return
    release = select_release(current_version())
    if not release:
        print("No eligible shfmt release")
        return
    # The workflow supplies only a read token for the open-PR lookup.
    for name in ("GH_TOKEN", "GITHUB_TOKEN"):
        os.environ.pop(name, None)
    root = Path.cwd()
    with tempfile.TemporaryDirectory(prefix="update-shfmt-") as tmp:
        scratch = Path(tmp).resolve()
        clone = scratch / "repo"
        git("clone", "--quiet", "--no-hardlinks", "--", str(root), str(clone))
        os.chdir(clone)
        try:
            git("switch", "--detach", "--quiet", base)
            proposal, patch, env = migration(base, release, scratch / "bin")
            if verify or output:
                # verify includes lint:shell, lint:pin-pairs, dogfood parity and
                # test:template:all. A single invocation keeps the gates in sync.
                subprocess.run(["task", "verify"], env=env, check=True)
                if git("rev-parse", "HEAD").decode().strip() != base or diff() != patch:
                    raise SystemExit("Prepared tree changed during verification")
        finally:
            os.chdir(root)
    if output:
        with output.open("x", encoding="utf-8") as stream:
            json.dump(proposal, stream)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify", action="store_true", help="also run task verify on the dry run")
    parser.add_argument("--output", type=Path, help="CI only: verify and export a proposal for publication")
    args = parser.parse_args()
    prepare(args.output, args.verify)
