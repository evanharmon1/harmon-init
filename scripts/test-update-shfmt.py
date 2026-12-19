"""Offline end-to-end preparation tests with a disposable repository and fake formatter."""

import contextlib
import io
import json
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from shfmt_release import PINS

ROOT = Path(__file__).resolve().parents[1]
prepare = runpy.run_path(str(ROOT / "scripts/update-shfmt.py"))["prepare"]
FILES = ("scripts/example.sh", "template/[% if enabled %]/example.sh",
         "template/scripts/[% if enabled %]example.sh[% endif %]")
VENDOR = ".claude/skills/example/owned.sh"


class Migration(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.addCleanup(os.chdir, Path.cwd())
        os.chdir(tmp.name)
        for name in (*FILES, VENDOR, *PINS):
            path = Path(name)
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("old\n", encoding="utf-8")
        for name in ("format-shell.sh", "skills-shfmt.sh"):
            shutil.copy(ROOT / "scripts" / name, "scripts")
        subprocess.run(["git", "init", "-q", "-b", "fixture"], check=True)
        subprocess.run(["git", "add", "."], check=True)
        subprocess.run(["git", "-c", "user.name=Fixture", "-c", "user.email=test@example.com",
                        "commit", "-qm", "fixture"], check=True)
        self.base = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
        self.output = Path.cwd() / "proposal.json"
        self.stub = '#!/bin/sh\nif [ "$1" = --filename ]; then cat; fi\n'
        self.task = '#!/bin/sh\ntest "$1" = verify && test -z "$GH_TOKEN" && test -z "$GITHUB_TOKEN"\n'
        self.publisher = {"open_update": lambda: False, "PREFIX": "bot/update-shfmt-",
                          "skipped": lambda branch: False}
        for stub in (
            patch.dict(os.environ, GITHUB_SHA=self.base, GH_TOKEN="fixture", GITHUB_TOKEN="fixture"),
            patch.dict(prepare.__globals__, current_version=lambda: "3.14.1",
                       select_release=lambda current: {"tag_name": "v3.15.0"},
                       prepare_release=self.install),
            patch.object(runpy, "run_path", return_value=self.publisher),
            contextlib.redirect_stdout(io.StringIO()),
        ):
            stub.__enter__()
            self.addCleanup(stub.__exit__, None, None, None)

    def install(self, release, bindir):
        self.assertNotIn("GH_TOKEN", os.environ)
        bindir.mkdir()
        for name, content in (("shfmt", self.stub), ("task", self.task)):
            path = bindir / name
            path.write_text(content, encoding="utf-8")
            path.chmod(0o755)
        version = release["tag_name"][1:]
        for name in PINS:
            Path(name).write_text(version + "\n", encoding="utf-8")
        return version

    def test_formatting_and_dry_run(self):
        self.stub = """#!/bin/sh
if [ "$1" = --filename ]; then
    case "$2" in *.sh) echo new ;; *) exit 1 ;; esac
else
    shift
    for file in "$@"; do
        case "$file" in scripts/example.sh|template/*) echo new > "$file" ;; esac
    done
fi
"""
        prepare()
        self.assertFalse(self.output.exists())
        prepare(self.output)
        plan = json.loads(self.output.read_text(encoding="utf-8"))
        self.assertEqual(plan["base"], self.base)
        self.assertEqual(plan["formatting"], dict.fromkeys(FILES, "new\n"))
        self.assertEqual(plan["pins"], dict.fromkeys(PINS, "3.15.0\n"))
        self.assertEqual(subprocess.check_output(["git", "diff"]), b"")

    def test_no_formatting_commit_needed(self):
        prepare(self.output)
        self.assertEqual(json.loads(self.output.read_text(encoding="utf-8"))["formatting"], {})

    def test_no_artifact_on_failure(self):
        self.task = "#!/bin/sh\nexit 1\n"
        with self.assertRaises(subprocess.CalledProcessError):
            prepare(self.output)
        self.assertFalse(self.output.exists())

    def test_unstable_or_vendored_edit(self):
        for change in ("echo x >> scripts/example.sh", f"echo x > {VENDOR}"):
            self.stub = "#!/bin/sh\n" + change + "\n"
            with self.assertRaisesRegex(SystemExit, "Second shfmt pass|Unexpected migration path"):
                prepare(self.output)
            self.assertFalse(self.output.exists())

    def test_wait_before_download(self):
        self.publisher["open_update"] = lambda: True
        prepare(self.output)
        self.assertFalse(self.output.exists())

    def test_declined_release_stops_before_install_and_verify(self):
        self.publisher["skipped"] = lambda branch: branch == "bot/update-shfmt-3.15.0"
        with patch.dict(prepare.__globals__, prepare_release=lambda *_: self.fail("unexpected install")), \
                patch("subprocess.run", wraps=subprocess.run) as run:
            prepare(self.output)
            self.assertFalse(any(call.args[0][0] == "task" for call in run.call_args_list))
        self.assertFalse(self.output.exists())
        # Local preview does not consult the App's closed drafts.
        prepare()
        with patch.dict(prepare.__globals__, select_release=lambda _: {"tag_name": "v3.15.1"}):
            prepare(self.output)
        self.assertEqual(json.loads(self.output.read_text(encoding="utf-8"))["version"], "3.15.1")

    def test_default_branch_dispatch(self):
        workflow = (ROOT / ".github/workflows/update-shfmt.yml").read_text(encoding="utf-8")
        prepare_job, publish = workflow.split("\n  publish:\n")
        prepare_job, validate = prepare_job.split("\n  validate:\n")
        self.assertNotIn("CI_APP_PRIVATE_KEY", prepare_job)
        self.assertIn("needs: prepare", validate)
        self.assertIn("publish-shfmt.py --validate", validate)
        self.assertNotIn("CI_APP_PRIVATE_KEY", validate)
        self.assertIn("needs: [prepare, validate]", publish)
        self.assertIn("VALIDATED_SHA256: ${{ needs.validate.outputs.sha256 }}", publish)
        self.assertNotIn("workflow_dispatch", workflow)
        self.assertIn("  repository_dispatch:\n    types: [update-shfmt]", workflow)

    def test_renovate_handoff(self):
        config = json.loads((ROOT / "renovate.json").read_text(encoding="utf-8"))
        rule, = [r for r in config["packageRules"] if r.get("matchPackageNames") == ["mvdan/sh"]]
        self.assertEqual(rule["matchManagers"], ["custom.regex"])
        self.assertEqual(set(rule["matchFileNames"]), set(PINS))
        self.assertFalse(rule["enabled"])


if __name__ == "__main__":
    unittest.main()
