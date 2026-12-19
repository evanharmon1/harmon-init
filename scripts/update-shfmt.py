"""Build a shfmt migration from HEAD in a disposable clone. Never publish here.

Both preview modes download and execute the candidate binary as the invoking
user, starting with --version. A temporary clone isolates edits only. For a
credential-free container preview see docs/architecture/ci-cd.md#shfmt-migrations."""

import argparse
import json
import os
from pathlib import Path
import runpy
import subprocess
import tempfile

from shfmt_release import PINS, current_version, prepare_release, select_release, shell_path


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
    # The normal wrapper's *.sh glob misses files with a conditional suffix.
    conditional = [os.fsdecode(p) for p in git("ls-files", "-z", "--", "template/").split(b"\0")
                   if p.endswith(b"[% endif %]") and shell_path(os.fsdecode(p))]

    def format_scripts():
        subprocess.run(["./scripts/format-shell.sh"], env=env, check=True)
        for name in conditional:
            # Give EditorConfig the shell extension it sees after rendering.
            file = Path(name)
            if file.is_symlink():
                raise SystemExit(f"Unexpected migration path: {name}")
            source = file.read_bytes()
            formatted = subprocess.check_output(
                ["shfmt", "--filename", name.removesuffix("[% endif %]")], input=source, env=env
            )
            if formatted != source:
                file.write_bytes(formatted)

    format_scripts()
    patch = diff()
    format_scripts()
    if diff() != patch:
        raise SystemExit("Second shfmt pass changed the migration")
    paths = {os.fsdecode(p) for p in git("diff", "--name-only", "-z", "HEAD").split(b"\0") if p}
    if not set(pins) <= paths or any(Path(p).read_bytes() != pins[p].encode() for p in pins):
        raise SystemExit("Incomplete or modified shfmt pins")
    formatting = {}
    for path in sorted(paths - set(pins)):
        file = Path(path)
        if not shell_path(path) or file.is_symlink():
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
    if output and publisher["skipped"](publisher["PREFIX"] + release["tag_name"][1:]):
        print("Already declined " + release["tag_name"])
        return
    # Publication repeats both checks in case PR state changed during preparation.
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
            # Ruleset fixtures derive the GitHub project from the fetch URL.
            git("remote", "set-url", "--push", "origin", "disabled://local-verification")
            git("remote", "set-url", "origin", "https://github.com/evanharmon1/harmon-init.git")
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
