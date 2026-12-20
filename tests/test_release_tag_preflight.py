import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "release_tag_preflight.py"


class ReleaseTagPreflightTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.repo = Path(tmp.name) / "checkout"
        self.origin = Path(tmp.name) / "origin.git"
        self.git("init", "-q", "--bare", str(self.origin), cwd=tmp.name)
        self.git("init", "-q", str(self.repo), cwd=tmp.name)
        self.git("config", "user.email", "test@example.invalid")
        self.git("config", "user.name", "Fixture")
        self.git("commit", "--allow-empty", "-qm", "first")
        self.first = self.git("rev-parse", "HEAD").strip()
        self.git("commit", "--allow-empty", "-qm", "second")
        self.head = self.git("rev-parse", "HEAD").strip()
        self.git("remote", "add", "origin", str(self.origin))

    def git(self, *args, cwd=None):
        return subprocess.check_output(
            ["git", *args], cwd=cwd or self.repo, text=True,
        )

    def preflight(self, tag, head=None):
        result = subprocess.run(
            [sys.executable, str(SCRIPT), "--tag", tag, "--head", head or self.head],
            cwd=self.repo, capture_output=True, text=True,
        )
        return result.returncode, result.stdout.strip()

    def test_exact_tag_absent_even_with_longer_matching_name(self):
        self.git("tag", "v1.2.30")
        self.git("push", "-q", "origin", "--tags")
        self.assertEqual(self.preflight("v1.2.3"), (0, "proceed"))

    def test_remote_lightweight_tag_on_exact_commit(self):
        self.git("tag", "v1.2.3")
        self.git("push", "-q", "origin", "--tags")
        self.git("tag", "-d", "v1.2.3")
        self.assertEqual(self.preflight("v1.2.3"), (0, "already_tagged"))

    def test_annotated_prefixed_tag_resolves_commit(self):
        self.git("tag", "-am", "stable", "miauyomi-v2.0.1")
        self.git("push", "-q", "origin", "--tags")
        self.assertEqual(self.preflight("miauyomi-v2.0.1"), (0, "already_tagged"))

    def test_different_commit_does_not_allow_build(self):
        self.git("tag", "v1.2.3", self.first)
        self.git("push", "-q", "origin", "--tags")
        self.assertEqual(self.preflight("v1.2.3"), (1, "collision"))

    def test_wrong_checkout_and_malformed_tag_block(self):
        self.assertEqual(self.preflight("v1.2.3", self.first), (1, "unverified"))
        self.assertEqual(self.preflight("v1.2.*"), (1, "unverified"))

    def test_unreachable_remote_does_not_look_absent(self):
        self.git("remote", "set-url", "origin", str(self.origin / "missing"))
        self.assertEqual(self.preflight("v1.2.3"), (1, "unverified"))
