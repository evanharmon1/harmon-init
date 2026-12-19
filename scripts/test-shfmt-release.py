"""Offline fixtures for the shfmt release and pin preparation step."""

import hashlib
import json
import os
import tempfile
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import patch

import shfmt_release as shfmt

OLD = "3.14.1"
NEW = "3.15.0"
NOW = datetime(2026, 12, 17, tzinfo=timezone.utc)


def release(version=NEW, **fields):
    return dict({
        "tag_name": "v" + version, "draft": False, "prerelease": False,
        "published_at": "2026-12-01T14:26:00Z",
    }, **fields)


class ReleaseTest(unittest.TestCase):
    def setUp(self):
        clock = patch.object(shfmt, "datetime", wraps=datetime)
        clock.start().now.return_value = NOW
        self.addCleanup(clock.stop)


class Discovery(ReleaseTest):
    def test_age_boundary(self):
        cutoff = NOW - timedelta(days=3)
        self.assertTrue(shfmt.eligible(release(published_at=cutoff.isoformat()), OLD, NOW))
        recent = release(published_at=(cutoff + timedelta(seconds=1)).isoformat())
        self.assertFalse(shfmt.eligible(recent, OLD, NOW))

    def test_no_candidate(self):
        ignored = [
            release(OLD), release("3.8.0"), release("3.16.0-rc.1"),
            release(prerelease=True), release(draft=True),
            release(published_at="9998-01-01T00:00:00Z"),
        ]
        with patch.object(shfmt, "fetch", return_value=json.dumps(ignored)):
            self.assertIsNone(shfmt.select_release(OLD))

    def test_highest_eligible_across_pages(self):
        pages = [[release(OLD)] * 99 + [release("3.14.2")], [release(), release("3.14.3")]]
        with patch.object(shfmt, "fetch", side_effect=list(map(json.dumps, pages))) as fetch:
            self.assertEqual(shfmt.select_release(OLD), release())
            self.assertTrue(fetch.call_args.args[0].endswith("page=2"))


class Preparation(ReleaseTest):
    def setUp(self):
        super().setUp()
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.addCleanup(os.chdir, Path.cwd())
        os.chdir(scratch.name)
        self.bindir = Path("bin")
        self.original = {}
        for name in shfmt.PINS:
            path = Path(name)
            path.parent.mkdir(parents=True, exist_ok=True)
            text = f"OTHER_VERSION={OLD}\nSHFMT_VERSION={OLD}"
            if name != shfmt.IMAGE:
                text += " # pin-pair: shfmt"
                for arch in ("amd64", "arm64"):
                    text += (f"\n  shfmt_arch={arch}\n"
                             "  # renovate: datasource=github-release-attachments "
                             f"depName=mvdan/sh digestVersion=v{OLD}\n"
                             f"  shfmt_sha256={'0' * 64} # pin-pair: shfmt")
            self.original[name] = text + "\n"
            path.write_text(self.original[name], encoding="utf-8")
        self.assets = []
        for target in ("linux_amd64", "linux_arm64", "darwin_amd64", "darwin_arm64"):
            name = f"shfmt_v{NEW}_{target}"
            digest = hashlib.sha256(name.encode()).hexdigest()
            self.assets.append({"name": name, "digest": "sha256:" + digest})
        self.release = release(assets=self.assets)
        for stub in (patch.object(shfmt.platform, "system", return_value="Linux"),
                     patch.object(shfmt.platform, "machine", return_value="x86_64"),
                     patch.object(shfmt, "fetch", side_effect=lambda url: Path(url).name.encode())):
            stub.start()
            self.addCleanup(stub.stop)

    def test_upgrade_and_repeat(self):
        with patch.object(shfmt.subprocess, "check_output", return_value=f"v{NEW}\n") as run:
            self.assertEqual(shfmt.prepare_release(self.release, self.bindir), NEW)
            run.assert_called_once()
            self.assertEqual((self.bindir / "shfmt").read_text(encoding="utf-8"), f"shfmt_v{NEW}_linux_amd64")
            with self.assertRaisesRegex(ValueError, "ineligible"):
                shfmt.prepare_release(self.release, self.bindir)
            run.assert_called_once()
        for path in shfmt.PINS:
            content = Path(path).read_text(encoding="utf-8")
            self.assertIn(f"SHFMT_VERSION={NEW}", content)
            self.assertIn(f"OTHER_VERSION={OLD}", content)
            if path != shfmt.IMAGE:
                assets = self.assets[2:] if path == shfmt.MACOS else self.assets[:2]
                for arch, asset in zip(("amd64", "arm64"), assets):
                    self.assertIn(f"shfmt_arch={arch}\n  # renovate: datasource=github-release-attachments "
                                  f"depName=mvdan/sh digestVersion=v{NEW}\n"
                                  f"  shfmt_sha256={asset['digest'][7:]}", content)

    def test_bad_assets_leave_pins_and_binary_untouched(self):
        for assets in (self.assets[:-1], self.assets * 2,
                       [dict(self.assets[0], digest=None)] + self.assets[1:],
                       [dict(self.assets[0], digest="sha256:" + "a" * 64)] + self.assets[1:],
                       self.assets[:-1] + [dict(self.assets[-1], digest="sha256:" + "f" * 64)]):
            with self.subTest(assets=assets), patch.object(shfmt.subprocess, "check_output") as run:
                with self.assertRaises(ValueError):
                    shfmt.prepare_release(release(assets=assets), self.bindir)
                run.assert_not_called()
                self.assertFalse((self.bindir / "shfmt").exists())
                for name, text in self.original.items():
                    self.assertEqual(Path(name).read_text(encoding="utf-8"), text)

    def test_bad_pin_pair_and_wrong_binary_version(self):
        path = Path(shfmt.MACOS)
        path.write_text(self.original[shfmt.MACOS].replace("digestVersion=v3", "digestVersion=v2"), encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "inconsistent"):
            shfmt.prepare_release(self.release, self.bindir)
        path.write_text(self.original[shfmt.MACOS], encoding="utf-8")
        with patch.object(shfmt.subprocess, "check_output", return_value=f"v{OLD}\n"):
            with self.assertRaisesRegex(ValueError, "did not report"):
                shfmt.prepare_release(self.release, self.bindir)
        for name, text in self.original.items():
            self.assertEqual(Path(name).read_text(encoding="utf-8"), text)


if __name__ == "__main__":
    unittest.main()
