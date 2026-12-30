"""Offline tests of the interactive oh-my-pi update with synthetic release assets."""

import hashlib
import importlib
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

omp = importlib.import_module("prepare-oh-my-pi")
TARGET = "2.0.0"
COMMIT = "a" * 40
IDENTITY = """subject=
    organizationName          = Stencil Labs, Inc.
Certificate:
            X509v3 Extended Key Usage:
                Code Signing
            X509v3 Key Usage: critical
                Digital Signature
"""


def elf(machine):
    return b"\x7fELF\x02\x01\x01" + bytes(11) + machine.to_bytes(2, "little") + bytes(44)


class PrepareTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = Path(temp.name) / "Dockerfile"
        self.original = (
            "ARG OTHER_VERSION=1.0.0\nARG OH_MY_PI_VERSION=1.0.0\n"
            "# notes\n# verified-for: 1.0.0\n"
            f"ARG OH_MY_PI_SHA256_AMD64={'1' * 64}\nARG OH_MY_PI_SHA256_ARM64={'2' * 64}\n"
        )
        self.path.write_text(self.original)
        self.files = {"omp-linux-x64": elf(62), "omp-linux-arm64": elf(183)}
        self.hashes = {name: hashlib.sha256(data).hexdigest() for name, data in self.files.items()}
        self.release = {
            "tag_name": "v2.0.0", "published_at": "2020-01-01T00:00:00Z",
            "draft": False, "prerelease": False,
            "assets": [{"name": name, "size": 64, "digest": f"sha256:{sha}"}
                       for name, sha in self.hashes.items()],
        }
        self.files["SHA256SUMS.txt"] = "".join(f"{sha}  {name}\n" for name, sha in self.hashes.items()).encode()
        self.files["SHA256SUMS.txt.p7s"] = b"fixture"
        for name in ("SHA256SUMS.txt", "SHA256SUMS.txt.p7s"):
            data = self.files[name]
            self.release["assets"].append({"name": name, "size": len(data),
                                           "digest": "sha256:" + hashlib.sha256(data).hexdigest()})
        for i, asset in enumerate(self.release["assets"]):
            asset["id"] = i
        self.identity = IDENTITY
        self.failure = None
        self.commit = COMMIT
        self.prompt = self.mock("builtins.input", return_value="approve 2.0.0")
        self.mock("builtins.print")
        self.tty = self.mock("sys.stdin.isatty", return_value=True)
        self.mock("sys.stdout.isatty", return_value=True)
        self.mock("subprocess.check_output", side_effect=self.command)

    def mock(self, name, **options):
        mock = patch(name, **options)
        self.addCleanup(mock.stop)
        return mock.start()

    def command(self, args, **kwargs):
        self.assertEqual(kwargs["timeout"], 900)
        self.assertEqual(kwargs["env"]["GH_HOST"], "github.com")
        if args[:2] == self.failure:
            raise subprocess.CalledProcessError(1, args)
        if args[:2] == ("gh", "api"):
            if args[2] == "repos/can1357/oh-my-pi/releases/tags/v2.0.0":
                return json.dumps(self.release)
            self.assertEqual(args[2], "repos/can1357/oh-my-pi/commits/refs/tags/v2.0.0")
            return self.commit
        if args[:3] == ("gh", "release", "download"):
            dest = Path(args[args.index("--dir") + 1])
            for i, arg in enumerate(args):
                if arg == "-p":
                    name = args[i + 1]
                    (dest / name).write_bytes(self.files[name])
        elif args[:3] == ("gh", "attestation", "verify"):
            self.assertEqual(args[3].name, "SHA256SUMS.txt")
            self.assertEqual(args[4:], ("--repo", "can1357/oh-my-pi", "--source-digest", COMMIT,
                                        "--signer-workflow", "can1357/oh-my-pi/.github/workflows/ci.yml"))
        elif args[:3] == ("openssl", "cms", "-verify"):
            self.assertNotIn("-noverify", args)
            self.assertEqual(args[args.index("-content") + 1].name, "SHA256SUMS.txt")
            args[args.index("-signer") + 1].write_text("-----BEGIN CERTIFICATE-----")
        elif args[:2] == ("openssl", "x509"):
            return self.identity
        else:
            self.fail(f"unexpected command: {args}")

    def reject(self, version=TARGET):
        before = self.path.read_bytes()
        with self.assertRaises((ValueError, subprocess.CalledProcessError)):
            omp.prepare(self.path, version)
        self.assertEqual(self.path.read_bytes(), before)

    def test_approval_updates_four_lines_together(self):
        omp.prepare(self.path, TARGET)
        self.prompt.assert_called_once()
        expected = self.original.replace("PI_VERSION=1.0.0", "PI_VERSION=2.0.0")
        expected = expected.replace("verified-for: 1.0.0", "verified-for: 2.0.0")
        expected = expected.replace("1" * 64, self.hashes["omp-linux-x64"])
        expected = expected.replace("2" * 64, self.hashes["omp-linux-arm64"])
        self.assertEqual(self.path.read_text(), expected)

    def test_decline_and_no_terminal(self):
        self.prompt.return_value = "approve 1.0.0"
        self.reject()
        self.prompt.reset_mock()
        self.tty.return_value = False
        self.reject()
        self.prompt.assert_not_called()

    def test_changed_during_review(self):
        def edit(_):
            self.path.write_text("concurrent edit")
            return "approve 2.0.0"

        self.prompt.side_effect = edit
        with self.assertRaisesRegex(ValueError, "changed"):
            omp.prepare(self.path, TARGET)
        self.assertEqual(self.path.read_text(), "concurrent edit")

    def test_asset_replaced(self):
        def replaced(_):
            self.release["assets"][0]["id"] = 42
            return "approve 2.0.0"

        self.prompt.side_effect = replaced
        self.reject()

    def test_timeout(self):
        with patch("subprocess.check_output", side_effect=subprocess.TimeoutExpired("gh", 900)):
            self.reject()
        self.prompt.assert_not_called()

    def test_tag_moved(self):
        def moved(_):
            self.commit = "b" * 40
            return "approve 2.0.0"

        self.prompt.side_effect = moved
        self.reject()

    def test_wrong_baseline_or_release(self):
        for version in ("1.0.0", "0.9.0", "v2.0.0", "2.0.0-rc", "../2.0.0"):
            self.reject(version)
        for broken in (self.original * 2, self.original.replace("# verified-for:", "# wrong marker:")):
            self.path.write_text(broken)
            self.reject()
        self.path.write_text(self.original)
        for bad in ({"prerelease": True}, {"draft": True}, {"tag_name": "v2.0.1"},
                    {"published_at": "2999-01-01T00:00:00Z"}):
            with patch.dict(self.release, bad):
                self.reject()
        self.prompt.assert_not_called()

    def test_provenance_errors(self):
        for self.failure in (("gh", "attestation"), ("openssl", "cms")):
            self.reject()
        self.failure = None
        for self.identity in (IDENTITY.replace("Stencil Labs", "Other"), IDENTITY.replace("Code Signing", "TLS"),
                              IDENTITY.replace("Digital Signature", "Key Encipherment")):
            self.reject()
        self.prompt.assert_not_called()

    def test_oversized_assets_stop_before_download(self):
        for asset in self.release["assets"]:
            size = 1025 if asset["name"].startswith("omp-linux") else 9
            with patch.dict(asset, size=size * 1024 * 1024):
                with self.assertRaisesRegex(ValueError, "advertised size"):
                    omp.release_metadata("v2.0.0")
        self.prompt.assert_not_called()

    def test_binary_and_manifest_errors(self):
        for bad in ({"size": 1}, {"digest": "sha256:" + "0" * 64}):
            with patch.dict(self.release["assets"][1], bad):
                self.reject()
        with patch.dict(self.files, {"SHA256SUMS.txt": self.files["SHA256SUMS.txt"] * 2}):
            self.reject()
        name = "omp-linux-arm64"
        self.files[name] = elf(183)[:-1] + b"X"
        self.reject()
        # An otherwise consistent release with the wrong architecture.
        self.files[name] = elf(62)
        self.release["assets"][1]["digest"] = self.release["assets"][0]["digest"]
        self.files["SHA256SUMS.txt"] = self.files["SHA256SUMS.txt"].replace(
            self.hashes[name].encode(), self.hashes["omp-linux-x64"].encode())
        self.reject()
        self.prompt.assert_not_called()


if __name__ == "__main__":
    unittest.main()
