"""Exercise shfmt publication entirely offline, including interrupted runs."""

import os
from pathlib import Path
import runpy
import unittest
from unittest.mock import patch

from shfmt_release import PINS

publish = runpy.run_path(str(Path(__file__).with_name("publish-shfmt.py")))["publish"]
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

    def invoke(self):
        files = {p: "100644" for p in PINS}
        files.update({SCRIPT: "100755", "link.sh": "120000", ".claude/skills/foo/x.sh": "100644",
                      "template/.claude/skills/foo/x.sh": "100644", "README.md": "100644"})
        tree = "".join(f"{mode} blob sha\t{p}\0" for p, mode in files.items()).encode()
        with patch.dict(os.environ, GITHUB_SHA="base", GITHUB_REPOSITORY=REPO), \
                patch.dict(publish.__globals__, api=self.api, expected_pins=lambda version: PIN_TEXT), \
                patch.object(Path, "read_bytes", return_value=b"original"), \
                patch("subprocess.check_output", return_value=tree):
            publish(self.plan)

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
