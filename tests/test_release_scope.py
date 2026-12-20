import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest

from scripts.release_scope import release_scope


class TestReleaseScope(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.repo = Path(temp.name)
        self.git("init", "-q")
        self.git("config", "user.name", "CI fixture")
        self.git("config", "user.email", "ci@example.invalid")
        self.git("config", "commit.gpgsign", "false")
        self.ci = ".github/workflows/QA checks.yml"
        self.write(self.ci, "original")
        self.write("src/app.txt", "app")
        self.before = self.commit()

    def git(self, *args):
        return subprocess.check_output(
            ["git", "-C", self.repo, *args], stderr=subprocess.DEVNULL,
        ).decode().strip()

    def write(self, path, text):
        full = self.repo / path
        full.parent.mkdir(parents=True, exist_ok=True)
        full.write_text(text)

    def commit(self, *, empty=False):
        self.git("add", "-A")
        self.git("commit", "-qm", "fixture", *(["--allow-empty"] if empty else []))
        return self.git("rev-parse", "HEAD")

    def decision(self, **overrides):
        args = dict(event="push", ref="refs/heads/main", release_ref="refs/heads/main",
                    protected=True, before=self.before, head=self.git("rev-parse", "HEAD"),
                    ci_only=[self.ci])
        return release_scope(self.repo, **(args | overrides))

    def test_ci_only_and_cli(self):
        self.write(self.ci, "new CI")
        head = self.commit()
        self.assertEqual(self.decision(), "skip")
        script = Path(__file__).resolve().parents[1] / "scripts" / "release_scope.py"
        result = subprocess.check_output([
            "python3", script, "--repo", self.repo, "--event", "push", "--protected", "true",
            "--ref", "refs/heads/main", "--before", self.before, "--head", head,
            "--ci-only", self.ci,
        ], text=True)
        self.assertEqual(result, "skip\n")

    def test_unusual_names_are_exact_bytes(self):
        paths = [self.ci, ".github/workflows/{test} [x]*?.yaml", "tests/a\tb\nç.data"]
        if os.name != "nt":
            paths.append("tests/raw-" + os.fsdecode(b"\xff") + ".data")
        for name in paths:
            self.write(name, "fixture")
        self.commit()
        self.assertEqual(self.decision(ci_only=paths), "skip")
        self.assertEqual(self.decision(ci_only=paths[:-1]), "continue")

    def test_mixed_commit_range_checks_every_path(self):
        self.write(self.ci, "new CI")
        self.commit()
        self.write("src/app.txt", "new app")
        self.commit()
        self.assertEqual(self.decision(), "continue")

    def test_rename_counts_source_and_destination(self):
        dest = self.repo / "src" / "QA checks.yml"
        (self.repo / self.ci).rename(dest)
        self.git("config", "diff.renames", "true")
        self.commit()
        self.assertEqual(self.decision(), "continue")

    def test_manual_unprotected_wrong_ref_invalid_commits_and_empty_allowlist(self):
        self.write(self.ci, "new CI")
        self.commit()
        for kwargs in [
            {"event": "workflow_dispatch"}, {"event": "pull_request"},
            {"ref": "refs/heads/beta"}, {"protected": False},
            {"before": ""}, {"before": "0" * 40}, {"before": "1" * 40},
            {"head": self.before}, {"ci_only": []}, {"ci_only": ["./" + self.ci]},
        ]:
            with self.subTest(kwargs=kwargs):
                self.assertEqual(self.decision(**kwargs), "continue")

    def test_no_diff_rewrite_or_missing_repo(self):
        newest = self.commit(empty=True)
        self.assertEqual(self.decision(), "continue")
        self.git("checkout", "--detach", self.before)
        self.write(self.ci, "branch without the later commit")
        self.commit()
        self.assertEqual(self.decision(before=newest), "continue")
        self.assertEqual(release_scope(
            self.repo / "missing", event="push", ref="refs/heads/main",
            release_ref="refs/heads/main", protected=True, before=self.before,
            head=newest, ci_only=[self.ci],
        ), "continue")


if __name__ == "__main__":
    unittest.main()
