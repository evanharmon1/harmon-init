"""Exercise shfmt publication entirely offline, including interrupted runs."""

import contextlib
import hashlib
import io
import json
import os
from pathlib import Path
import runpy
import subprocess
import unittest
from unittest.mock import patch

from shfmt_release import PINS

publisher = runpy.run_path(str(Path(__file__).with_name("publish-shfmt.py")))
publish = publisher["publish"]
process = publisher["process"]
BRANCH = "bot/update-shfmt-3.15.0"
REPO = "example/repo"
OPEN = "pulls?state=open&base=main&per_page=100&page="
CLOSED = f"pulls?state=closed&head=example:{BRANCH}&base=main&per_page=100&page=1"
PIN_TEXT = {path: "updated" for path in PINS}
SCRIPT = "scripts/example.sh"


def proposal(ref=BRANCH, repo=REPO, actor=295644852):
    return {"head": {"ref": ref, "repo": {"full_name": repo} if repo else None},
            "base": {"ref": "main"}, "user": {"id": actor}, "merged_at": None, "html_url": "url"}


class Publication(unittest.TestCase):
    def setUp(self):
        self.plan = {"base": "base", "version": "3.15.0", "pins": PIN_TEXT.copy(),
                     "formatting": {SCRIPT: "formatted"}}
        self.responses = {
            OPEN + "1": [], CLOSED: [],
            "git/ref/heads/main": {"object": {"sha": "base"}},
            "git/commits/base": {"tree": {"sha": "original"}},
            f"git/matching-refs/heads/{BRANCH}": [],
        }
        self.writes = []
        self.trees = {"original": "pins", "pins": "formatted"}

    def api(self, path, **data):
        if not data:
            return self.responses[path]
        self.writes.append((path, data))
        if path == "git/trees":
            return {"sha": self.trees[data["base_tree"]]}
        if path == "git/commits":
            sha = data["tree"] + "-commit"
            self.responses["git/commits/" + sha] = {
                "tree": {"sha": data["tree"]}, "parents": [{"sha": p} for p in data["parents"]]}
            return {"sha": sha}
        if path == "git/refs":
            ref = {"ref": data["ref"], "object": {"sha": data["sha"]}}
            self.responses[f"git/matching-refs/heads/{BRANCH}"].append(ref)
            self.responses[f"git/ref/heads/{BRANCH}"] = ref
            return ref
        self.assertEqual(path, "pulls")
        self.responses[OPEN + "1"].append(proposal())
        return {"draft": True, "head": self.responses[f"git/ref/heads/{BRANCH}"]["object"], "html_url": "url"}

    def invoke(self, validate_only=False, original=b"original", digest=None):
        files = {p: "100644" for p in PINS}
        files.update({SCRIPT: "100755", "link.sh": "120000", ".claude/skills/foo/x.sh": "100644",
                      "template/.claude/skills/foo/x.sh": "100644", "README.md": "100644"})
        tree = "".join(f"{mode} blob sha\t{p}\0" for p, mode in files.items()).encode()
        with patch.dict(os.environ, GITHUB_SHA="base", GITHUB_REPOSITORY=REPO), \
                patch.dict(publish.__globals__, api=self.api, expected_pins=lambda version: PIN_TEXT), \
                patch.object(Path, "read_bytes", return_value=original), \
                patch("subprocess.check_output", return_value=tree):
            data = json.dumps(self.plan).encode()
            if digest is None:
                digest = hashlib.sha256(data).hexdigest()
            with patch.dict(os.environ, VALIDATED_SHA256=digest):
                process(data, validate_only)

    def test_validation_binds_case_separator_and_indentation_migration(self):
        old = b'num() { case "$1" in x) return 1 ;; esac }\nif true; then\n  echo yes\nfi\n'
        self.plan["formatting"][SCRIPT] = old.decode().replace("esac }", "esac; }").replace("  echo", "    echo")
        output = io.StringIO()
        with contextlib.redirect_stdout(output):
            self.invoke(validate_only=True, original=old)
        self.assertEqual(self.writes, [])
        digest = output.getvalue().strip().removeprefix("sha256=")
        self.assertEqual(digest, hashlib.sha256(json.dumps(self.plan).encode()).hexdigest())
        self.plan["formatting"][SCRIPT] = "echo different\n"
        for changed in (digest, ""):
            with self.assertRaisesRegex(SystemExit, "validation"):
                self.invoke(digest=changed)
        self.assertEqual(self.writes, [])

    def test_formatter_failures_stop_before_digest(self):
        diagnostic = (b"1:4: expected command\r\n::error::oops ##[warning]bad\x1b\xff"
                      + b"x" * 1000 + b"END")
        for error, category in [
            (FileNotFoundError(), "cannot start"),
            (subprocess.TimeoutExpired("shfmt", 30, stderr=diagnostic), "timed out"),
            (subprocess.CalledProcessError(1, "shfmt", stderr=diagnostic), "exit 1"),
        ]:
            with self.subTest(category=category):
                self.plan["formatting"][SCRIPT] = "  echo ok\n"
                output = io.StringIO()
                with contextlib.redirect_stdout(output), patch("subprocess.run", side_effect=error), \
                        self.assertRaises(SystemExit) as failure:
                    self.invoke(validate_only=True, original=b"echo ok\n")
                message = str(failure.exception)
                self.assertIn(SCRIPT, message)
                self.assertIn(category, message)
                if getattr(error, "stderr", None):
                    self.assertIn("expected command", message)
                self.assertTrue(message.isascii() and message.isprintable())
                self.assertLess(len(message), 600)
                for unsafe in ("::", "##[", "END"):
                    self.assertNotIn(unsafe, message)
                self.assertEqual(output.getvalue(), "")
                self.assertEqual(self.writes, [])

    def test_formatter_failure_quotes_path_without_stderr(self):
        path = "scripts/a\n::error:: ##[warning]" + "x" * 1000 + ".sh"
        with patch("subprocess.run", side_effect=subprocess.CalledProcessError(2, "shfmt")), \
                self.assertRaises(SystemExit) as failure:
            publisher["check_formatting"](path, b"echo ok", b" echo ok")
        message = str(failure.exception)
        self.assertIn("scripts/a", message)
        self.assertIn("exit 2", message)
        self.assertTrue(message.endswith(": no stderr"))
        self.assertTrue(message.isprintable())
        self.assertLess(len(message), 300)
        self.assertNotIn("::", message)
        self.assertNotIn("##[", message)

    def test_behavior_changes_rejected_before_publication(self):
        for before, after in [
            ("deploy staging", "deploy production"),
            ('echo "a b"', 'echo "ab"'),
            ("echo a b", "echo ab"),
            ("cat <<EOF\ncontent\nEOF", "cat <<EOF\n content\nEOF"),
            ("echo 2 >log", "echo 2>log"),
            ("#!/bin/bash\necho ok", " #!/bin/bash\necho ok"),
            ("true", "true\nfalse"),
        ]:
            with self.subTest(after=after), self.assertRaisesRegex(SystemExit, "^Unverified shfmt change:"):
                self.plan["formatting"][SCRIPT] = after + "\n"
                self.invoke(validate_only=True, original=(before + "\n").encode())
        self.assertEqual(self.writes, [])

    def test_separate_commits_and_idempotent_rerun(self):
        self.invoke()
        self.assertEqual([path for path, _ in self.writes],
                         ["git/trees", "git/trees", "git/commits", "git/commits", "git/refs", "pulls"])
        pins, formatting, first, second, ref, pr = [data for _, data in self.writes]
        self.assertEqual({item["path"] for item in pins["tree"]}, set(PINS))
        self.assertEqual(formatting["tree"], [
            {"path": SCRIPT, "content": "formatted", "mode": "100755", "type": "blob"}])
        self.assertEqual(first["parents"], ["base"])
        self.assertEqual(second["parents"], ["pins-commit"])
        self.assertEqual(ref, {"ref": "refs/heads/" + BRANCH, "sha": "formatted-commit"})
        self.assertTrue(pr["draft"])
        self.assertTrue(pr["title"].startswith("fix("))
        self.assertEqual((pr["base"], pr["head"]), ("main", BRANCH))
        self.writes.clear()
        self.invoke()
        self.assertEqual(self.writes, [])

    def test_no_formatting_commit(self):
        self.plan["formatting"] = {}
        self.invoke()
        self.assertEqual([path for path, _ in self.writes], ["git/trees", "git/commits", "git/refs", "pulls"])
        self.assertEqual(self.writes[-2][1]["sha"], "pins-commit")

    def test_wait_for_renovate_or_other_version_on_later_page(self):
        self.responses[OPEN + "1"] = [proposal(repo="fork/repo")] * 100
        for branch in ("renovate/shfmt", "bot/update-shfmt-3.15.1"):
            self.responses[OPEN + "2"] = [proposal(ref=branch)]
            self.invoke()
        self.assertEqual(self.writes, [])

    def test_skip_closed_app_proposal_only(self):
        self.responses[CLOSED] = [proposal(actor=42), proposal()]
        self.invoke()
        self.assertEqual(self.writes, [])
        self.responses[CLOSED] = [proposal(actor=42), proposal(repo=None)]
        self.invoke()
        self.assertEqual(self.writes[-1][0], "pulls")

    def test_resume_without_overwriting_existing_ref(self):
        self.invoke()
        self.responses[OPEN + "1"] = []  # Model a successful ref creation but no PR.
        self.writes.clear()
        first = self.responses["git/commits/pins-commit"]
        second = self.responses["git/commits/formatted-commit"]
        for commit, field, value in [(first, "parents", [{"sha": "stale"}]),
                                     (first, "tree", {"sha": "human edits"}),
                                     (second, "tree", {"sha": "human edits"}),
                                     (second, "parents", [{"sha": "base"}, {"sha": "other"}])]:
            with patch.dict(commit, {field: value}), self.assertRaises(SystemExit):
                self.invoke()
        self.assertTrue(all(path == "git/trees" for path, _ in self.writes))
        self.writes.clear()
        self.invoke()
        self.assertEqual([path for path, _ in self.writes], ["git/trees", "git/trees", "pulls"])

    def test_reject_wrong_base_or_altered_pins(self):
        for changes in ({"base": "old"}, {"pins": {}}, {"pins": {**PIN_TEXT, PINS[0]: "extra edit"}}):
            with patch.dict(self.plan, changes), self.assertRaises(SystemExit):
                self.invoke()
        self.responses["git/ref/heads/main"]["object"]["sha"] = "newer"
        with self.assertRaises(SystemExit):
            self.invoke()
        self.assertEqual(self.writes, [])

    def test_main_moves_before_ref_creation(self):
        original = self.api

        def concurrent(path, **data):
            if path == "git/ref/heads/main" and self.writes:
                return {"object": {"sha": "newer"}}
            return original(path, **data)

        with patch.object(self, "api", concurrent), self.assertRaisesRegex(SystemExit, "main moved"):
            self.invoke()
        self.assertEqual([path for path, _ in self.writes],
                         ["git/trees", "git/trees", "git/commits", "git/commits"])

    def test_human_push_before_draft(self):
        original = self.api

        def concurrent(path, **data):
            if path == f"git/ref/heads/{BRANCH}":
                return {"object": {"sha": "human"}}
            return original(path, **data)

        with patch.object(self, "api", concurrent), self.assertRaisesRegex(SystemExit, "moved before draft"):
            self.invoke()
        self.assertEqual(self.writes[-1][0], "git/refs")

    def test_reject_unsafe_formatting_paths(self):
        for path in ("README.md", "unknown.sh", "link.sh", ".claude/skills/foo/x.sh",
                     "template/.claude/skills/foo/x.sh", "../escape.sh"):
            self.plan["formatting"] = {path: "changed"}
            with self.assertRaises(SystemExit):
                self.invoke()
        self.assertEqual(self.writes, [])


if __name__ == "__main__":
    unittest.main()
