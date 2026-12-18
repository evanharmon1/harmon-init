"""Exercise the scheduled Node PR publisher without credentials or network."""

import os
import runpy
import unittest
from pathlib import Path
from unittest.mock import patch

publish = runpy.run_path(str(Path(__file__).with_name("publish-node.py")))["publish"]
REPO = "example/repo"
BRANCH = "bot/update-node-24.24.0"
PINS = "NODE_VERSION=24.24.0 # pin-pair: node\n"


class Publication(unittest.TestCase):
    def setUp(self):
        self.calls = []
        self.responses = {
            "pulls?state=open&base=main&per_page=100&page=1": [],
            f"pulls?state=closed&head=example:{BRANCH}&per_page=1": [],
            "git/ref/heads/main": {"object": {"sha": "base"}},
            "git/commits/base": {"tree": {"sha": "old"}},
            "git/trees": {"sha": "new"},
            f"git/matching-refs/heads/{BRANCH}": [],
            "git/commits": {"sha": "tip"},
            "git/refs": {},
            "pulls": {"draft": True, "head": {"sha": "tip"}, "html_url": "url"},
        }

    def api(self, path, **data):
        if data:
            self.calls.append((path, data))
        return self.responses[path]

    def invoke(self, old="old", content=PINS):
        with patch.dict(os.environ, GITHUB_SHA="base", GITHUB_REPOSITORY=REPO), \
                patch.dict(publish.__globals__, api=self.api), \
                patch.object(Path, "read_text", return_value=content), \
                patch("subprocess.check_output", return_value=old):
            publish()

    def test_missing_or_duplicate_version(self):
        for content in ("", PINS + PINS):
            with self.assertRaisesRegex(SystemExit, "exactly one"):
                self.invoke(content=content)
        self.assertEqual(self.calls, [])

    def test_skip(self):
        self.invoke(PINS)
        for ref in (BRANCH, "renovate/node-24.x"):
            self.responses["pulls?state=open&base=main&per_page=100&page=1"] = [
                {"head": {"ref": ref, "repo": {"full_name": REPO}}, "html_url": "url"}
            ]
            self.invoke()
        self.assertEqual(self.calls, [])

    def test_skip_closed_version(self):
        self.responses[f"pulls?state=closed&head=example:{BRANCH}&per_page=1"] = [{"state": "closed"}]
        self.invoke()
        self.assertEqual(self.calls, [])

    def test_publish(self):
        self.responses["pulls?state=open&base=main&per_page=100&page=1"] = [
            {"head": {"ref": "renovate/node-types", "repo": {"full_name": REPO}}}
        ]
        self.invoke()
        self.assertEqual([path for path, _ in self.calls],
                         ["git/trees", "git/commits", "git/refs", "pulls"])
        entry, = self.calls[0][1]["tree"]
        self.assertEqual(entry["path"], "images/devcontainer/versions.env")
        self.assertEqual(entry["content"], PINS)
        self.assertEqual(self.calls[2][1], {"ref": "refs/heads/" + BRANCH, "sha": "tip"})
        self.assertTrue(self.calls[3][1]["draft"])
        self.assertEqual(self.calls[3][1]["head"], BRANCH)
        self.assertIn("commit `tip`", self.calls[3][1]["body"])

    def test_concurrent_change_does_not_attest_a_different_head(self):
        self.responses["pulls"]["head"]["sha"] = "different"
        with self.assertRaisesRegex(SystemExit, "Unexpected Node PR head"):
            self.invoke()
        self.assertIn("commit `tip`", self.calls[3][1]["body"])
        self.assertEqual(self.calls[3][1]["head"], BRANCH)

    def test_resume_only_matching_branch(self):
        self.responses[f"git/matching-refs/heads/{BRANCH}"] = [
            {"ref": "refs/heads/" + BRANCH, "object": {"sha": "tip"}}
        ]
        self.responses["git/commits/tip"] = {"tree": {"sha": "other"}, "parents": [{"sha": "base"}]}
        with self.assertRaises(SystemExit):
            self.invoke()
        self.responses["git/commits/tip"]["tree"]["sha"] = "new"
        self.responses["git/commits/tip"]["parents"] = [{"sha": "old-base"}]
        with self.assertRaisesRegex(SystemExit, "Inspect the existing branch"):
            self.invoke()
        self.assertEqual([path for path, _ in self.calls], ["git/trees", "git/trees"])
        self.calls.clear()
        self.responses["git/commits/tip"]["parents"] = [{"sha": "base"}]
        self.invoke()
        self.assertEqual([path for path, _ in self.calls], ["git/trees", "pulls"])

    def test_moved_main(self):
        self.responses["git/ref/heads/main"]["object"]["sha"] = "later"
        with self.assertRaises(SystemExit):
            self.invoke()
        self.assertEqual(self.calls, [])


if __name__ == "__main__":
    unittest.main()
