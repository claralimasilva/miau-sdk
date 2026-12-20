#!/usr/bin/env python3
"""Read-only preflight for workflows that create a new Android release tag."""
import argparse
import re
import subprocess
import sys

TAG = re.compile(r"(?:[a-z][a-z0-9-]*-)?v[0-9]+\.[0-9]+\.[0-9]+")
OID = re.compile(r"[0-9a-f]{40}")


def release_tag(repo, *, tag, head):
    """Return proceed, already_tagged, collision, or unverified. Never publish."""
    if not TAG.fullmatch(tag) or not OID.fullmatch(head):
        return "unverified"
    ref = f"refs/tags/{tag}"
    try:
        local = subprocess.check_output(
            ["git", "-C", repo, "rev-parse", "--verify", "HEAD"],
            stderr=subprocess.DEVNULL, timeout=10,
        ).decode("ascii").strip()
        if local != head:
            return "unverified"
        remote = subprocess.run(
            ["git", "-C", repo, "ls-remote", "--exit-code", "--tags", "origin",
             ref, f"{ref}^{{}}"],
            capture_output=True, timeout=25, check=False,
        )
        if remote.returncode == 2 and not remote.stdout.strip():
            return "proceed"
        if remote.returncode:
            return "unverified"
        rows = {}
        for line in remote.stdout.decode("ascii").splitlines():
            oid, name = line.split("\t")
            if not OID.fullmatch(oid) or name not in (ref, f"{ref}^{{}}"):
                return "unverified"
            if name in rows:
                return "unverified"
            rows[name] = oid
        if ref not in rows:
            return "unverified"
        return ("already_tagged" if rows.get(f"{ref}^{{}}", rows[ref]) == head
                else "collision")
    except (OSError, ValueError, subprocess.SubprocessError):
        return "unverified"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", default=".")
    parser.add_argument("--tag", required=True)
    parser.add_argument("--head", required=True)
    args = parser.parse_args()
    result = release_tag(args.repo, tag=args.tag, head=args.head)
    print(result)
    return 0 if result in {"proceed", "already_tagged"} else 1


if __name__ == "__main__":
    sys.exit(main())
