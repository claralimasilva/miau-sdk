#!/usr/bin/env python3
"""Read-only comparison with a trusted, actually executed default-branch run."""
import argparse
import json
import re
import subprocess
from urllib.parse import quote, urlencode

OID = re.compile(r"[0-9a-f]{40}")
REPO = re.compile(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+")
REQUIRED_STEPS = (
    "Resolve dependencies",
    "Verify formatting",
    "Analyze",
    "Run Flutter tests",
)


def positive_int(value):
    return type(value) is int and value > 0


def evidence(api, repository, workflow_id, job_name, tree):
    """Return a direct successful run/attempt for tree, otherwise None.

    The calling workflow supplies a trusted workflow ID and exact job name.
    API metadata comes from GitHub, never a PR artifact or check description.
    """
    if not REPO.fullmatch(repository) or not OID.fullmatch(tree):
        return None
    if not positive_int(workflow_id) or not job_name:
        return None
    prefix = f"repos/{repository}"
    try:
        repo = api(prefix)
        branch = repo["default_branch"]
        if repo["full_name"].lower() != repository.lower() or not branch:
            return None
        if api(f"{prefix}/branches/{quote(branch, safe='')}").get("protected") is not True:
            return None
        query = urlencode({
            "branch": branch, "event": "push", "status": "success", "per_page": 10,
        })
        runs = api(f"{prefix}/actions/workflows/{workflow_id}/runs?{query}")
        for run in runs["workflow_runs"][:10]:
            head = run.get("head_repository") or {}
            run_id, attempt = run.get("id"), run.get("run_attempt")
            commit = run.get("head_sha") or ""
            if (
                head.get("full_name", "").lower() != repository.lower()
                or run.get("workflow_id") != workflow_id
                or run.get("event") != "push"
                or run.get("head_branch") != branch
                or run.get("status") != "completed"
                or run.get("conclusion") != "success"
                or not positive_int(run_id) or not positive_int(attempt)
                or not OID.fullmatch(commit)
            ):
                continue
            tested = api(f"{prefix}/git/commits/{commit}")
            if tested.get("sha") != commit or tested.get("tree", {}).get("sha") != tree:
                continue
            jobs = api(f"{prefix}/actions/runs/{run_id}/attempts/{attempt}/jobs?per_page=100")
            matches = [job for job in jobs["jobs"] if job.get("name") == job_name]
            if jobs.get("total_count") != len(jobs["jobs"]) or len(matches) != 1:
                continue
            job = matches[0]
            if (
                job.get("run_id") != run_id
                or job.get("status") != "completed"
                or job.get("conclusion") != "success"
            ):
                continue
            steps = job.get("steps", [])
            if all(
                len(named := [step for step in steps if step.get("name") == name]) == 1
                and named[0].get("status") == "completed"
                and named[0].get("conclusion") == "success"
                for name in REQUIRED_STEPS
            ):
                return (run_id, attempt)
    except (AttributeError, KeyError, TypeError, ValueError, OSError, subprocess.SubprocessError):
        # Missing permission, rate limit, network, malformed response, timeout:
        # none provide evidence. Consumers must run the normal checks instead.
        return None
    return None


def github_api(path):
    return json.loads(subprocess.check_output(
        ["gh", "api", "--hostname", "github.com", path],
        timeout=8, stderr=subprocess.DEVNULL, text=True,
    ))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repository", required=True)
    parser.add_argument("--workflow-id", type=int, required=True)
    parser.add_argument("--job", required=True)
    args = parser.parse_args()
    try:
        dirty = subprocess.check_output(
            ["git", "status", "--porcelain", "--untracked-files=all",
             "--ignore-submodules=none"], timeout=5, text=True,
        )
        tree = "" if dirty else subprocess.check_output(
            ["git", "rev-parse", "HEAD^{tree}"], timeout=5, text=True,
        ).strip()
    except (OSError, subprocess.SubprocessError):
        tree = ""
    result = evidence(github_api, args.repository, args.workflow_id, args.job, tree)
    # Print one conservative decision to stdout. No variable injection and no
    # release/action side effects. Timeout/other nonzero exit also means rerun.
    print("match" if result else "rerun")


if __name__ == "__main__":
    main()
