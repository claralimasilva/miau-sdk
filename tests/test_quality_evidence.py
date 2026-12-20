import copy
import subprocess
import unittest

from scripts.quality_evidence import REQUIRED_STEPS, evidence

REPO = "miau/exemplo"
TREE = "a" * 40
HEAD = "b" * 40
WORKFLOW = 123
JOB = "quality / checks"


class TestEvidence(unittest.TestCase):
    def setUp(self):
        self.protected = True
        self.run = {
            "id": 42, "run_attempt": 2, "workflow_id": WORKFLOW,
            "event": "push", "head_branch": "main", "status": "completed",
            "conclusion": "success", "head_sha": HEAD,
            "head_repository": {"full_name": REPO},
        }
        self.commit = {"sha": HEAD, "tree": {"sha": TREE}}
        self.job = {
            "run_id": 42, "name": JOB, "status": "completed", "conclusion": "success",
            "steps": [
                {"name": name, "status": "completed", "conclusion": "success"}
                for name in REQUIRED_STEPS
            ],
        }
        self.jobs = [self.job]

    def api(self, path):
        if path.endswith(f"repos/{REPO}"):
            return {"full_name": REPO, "default_branch": "main"}
        if path.endswith("/branches/main"):
            return {"protected": self.protected}
        if f"/workflows/{WORKFLOW}/runs?" in path:
            return {"workflow_runs": [self.run]}
        if path.endswith(f"/git/commits/{HEAD}"):
            return self.commit
        if "/runs/42/attempts/2/jobs?" in path:
            return {"total_count": len(self.jobs), "jobs": self.jobs}
        raise AssertionError(path)

    def check(self):
        return evidence(self.api, REPO, WORKFLOW, JOB, TREE)

    def test_exact_tree_across_distinct_commits(self):
        self.assertEqual(self.check(), (42, 2))

    def test_tree_change_never_reused(self):
        self.commit["tree"]["sha"] = "f" * 40
        self.assertIsNone(self.check())

    def test_fork_event_workflow_or_failure_never_reused(self):
        original = copy.deepcopy(self.run)
        for key, value in [
            ("head_repository", {"full_name": "fork/exemplo"}),
            ("event", "pull_request"), ("head_branch", "feature"),
            ("workflow_id", 321), ("conclusion", "failure"), ("status", "queued"),
        ]:
            with self.subTest(key=key):
                self.run = {**original, key: value}
                self.assertIsNone(self.check())

    def test_skipped_steps_or_ambiguous_job_rerun(self):
        self.job["steps"][-1]["conclusion"] = "skipped"
        self.assertIsNone(self.check())
        self.job["steps"][-1]["conclusion"] = "success"
        self.jobs.append(copy.deepcopy(self.job))
        self.assertIsNone(self.check())

    def test_unprotected_branch_reruns(self):
        self.protected = False
        self.assertIsNone(self.check())

    def test_api_error_or_timeout_reruns(self):
        def broken(_):
            raise subprocess.TimeoutExpired("gh", 8)
        self.assertIsNone(evidence(broken, REPO, WORKFLOW, JOB, TREE))
        self.assertIsNone(evidence(lambda _: {"bad": 1}, REPO, WORKFLOW, JOB, TREE))


if __name__ == "__main__":
    unittest.main()
