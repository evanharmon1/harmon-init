"""Offline updater tests using Node's actual signed v24.24.0 distribution manifest."""

import hashlib
import importlib
import json
import subprocess
import tempfile
import unittest
from datetime import date
from pathlib import Path
from unittest.mock import patch

node = importlib.import_module("update-node")
FIXTURE = node.ROOT / "tests/fixtures/node-v24.24.0"
PREVIOUS = "24.23.0"
TARGET = "24.24.0"
INDEX = [{"version": "v" + TARGET, "date": "2026-12-09"}]


def fixture(name):
    if name == "index.json":
        return json.dumps(INDEX).encode()
    version, filename = name.split("/")
    if version != "v" + TARGET:
        raise AssertionError(name)
    return (FIXTURE / filename).read_bytes()


class UpdateTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.pins = Path(temp.name) / "versions.env"
        self.original = (
            "OTHER_VERSION=24.23.0\n"
            f"NODE_VERSION={PREVIOUS} # pin-pair: node\n"
            f"# verified-for: {PREVIOUS}\nnode_amd64_sha256={'1' * 64} # pin-pair: node\n"
            f"# verified-for: {PREVIOUS}\nnode_arm64_sha256={'2' * 64} # pin-pair: node\n"
        )
        self.pins.write_text(self.original, encoding="utf-8")
        clock = patch.object(node, "datetime")
        clock.start().now.return_value.date.return_value = date(2026, 12, 16)
        self.addCleanup(clock.stop)
        download = patch.object(node, "fetch", side_effect=fixture)
        self.fetch = download.start()
        self.addCleanup(download.stop)

    def test_reviewed_public_keyring(self):
        # nodejs/release-keys @ 55afc97, gpg-only-active-keys/pubring.kbx
        self.assertEqual(
            hashlib.sha256(node.KEYRING.read_bytes()).hexdigest(),
            "bb8e51afef919d60bd3731086d61e075a065877a05f0f93cbaf9e8dbe67535ad",
        )

    def test_signed_update_and_rerun(self):
        node.update(self.pins, TARGET)
        expected = self.original.replace("NODE_VERSION=" + PREVIOUS, "NODE_VERSION=" + TARGET)
        expected = expected.replace("verified-for: " + PREVIOUS, "verified-for: " + TARGET)
        expected = expected.replace("1" * 64, "e18f625c59096773a08eabc889e41a9b44a265478ca3ad36441b66f8216dde17")
        expected = expected.replace("2" * 64, "1d72b6c0f94bed300f455af7a57c373b1b899cf6768c51176b336a200db5de31")
        self.assertEqual(self.pins.read_text(encoding="utf-8"), expected)
        node.update(self.pins)
        self.assertEqual(self.pins.read_text(encoding="utf-8"), expected)

    def test_unknown_signer(self):
        empty = self.pins.with_suffix(".gpg")
        empty.touch()
        with patch.object(node, "KEYRING", empty), self.assertRaises(subprocess.CalledProcessError):
            node.update(self.pins)
        self.assertEqual(self.pins.read_text(encoding="utf-8"), self.original)

    def test_tampered_manifest(self):
        self.fetch.side_effect = lambda name: fixture(name) + (b"extra\n" if name.endswith(".txt") else b"")
        with self.assertRaises(subprocess.CalledProcessError):
            node.update(self.pins)
        self.assertEqual(self.pins.read_text(encoding="utf-8"), self.original)

    def test_manifest_errors_leave_both_architectures_untouched(self):
        manifest = (FIXTURE / "SHASUMS256.txt").read_text(encoding="ascii")
        arm = next(line for line in manifest.splitlines() if "linux-arm64.tar.xz" in line)
        for bad in (manifest.replace(TARGET, PREVIOUS), manifest.replace(arm, ""),
                    manifest + arm + "\n", manifest.replace(arm, arm[1:])):
            with patch.object(node, "verified_manifest", return_value=bad), self.assertRaises(ValueError):
                node.update(self.pins)
            self.assertEqual(self.pins.read_text(encoding="utf-8"), self.original)

    def test_policy(self):
        releases = INDEX + [{"version": "v" + v, "date": "2026-12-01"}
                            for v in ("25.0.0", "24.25.0-rc.1", "24.9.9")]
        self.assertIsNone(node.select_release(PREVIOUS, None, releases, date(2026, 12, 12)))
        self.assertEqual(node.select_release(PREVIOUS, None, releases, date(2026, 12, 13)), TARGET)
        for requested in (PREVIOUS, "25.0.0", "24.24.1", "../24.24.0", "24.9.9", TARGET):
            with self.assertRaises(ValueError):
                node.select_release(PREVIOUS, requested, releases, date(2026, 12, 12))


if __name__ == "__main__":
    unittest.main()
