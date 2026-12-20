#!/usr/bin/env python3
"""Read-only negative filter: 'skip' only proves an allowlisted CI-only push."""
import argparse
import os
import re
import subprocess

OID = re.compile(r"[0-9a-f]{40}")


def git(repo, *args):
    return subprocess.check_output(
        ["git", "-C", repo, *args], stderr=subprocess.DEVNULL, timeout=10,
    )


def release_scope(repo, *, event, ref, release_ref, protected, before, head, ci_only):
    """Never authorize a release. 'continue' means keep normal prerequisites."""
    if (
        event != "push" or ref != release_ref or not release_ref.startswith("refs/heads/")
        or protected is not True or not OID.fullmatch(before) or not OID.fullmatch(head)
        or not ci_only or before == head
    ):
        return "continue"
    allowed = {os.fsencode(path) for path in ci_only}
    if any(not p or b"\0" in p or any(x in (b"", b".", b"..") for x in p.split(b"/"))
           for p in allowed):
        return "continue"

    try:
        if git(repo, "rev-parse", "--verify", "HEAD").strip() != head.encode("ascii"):
            return "continue"
        if git(repo, "cat-file", "-t", before).strip() != b"commit":
            return "continue"
        if git(repo, "cat-file", "-t", head).strip() != b"commit":
            return "continue"
        git(repo, "merge-base", "--is-ancestor", before, head)
        # Full trees, not a pathspec and not a list limited by a hosted diff API.
        # --no-renames turns a move into removal + addition, checking both names.
        diff = git(repo, "diff", "--name-only", "-z", "--no-renames", "--no-ext-diff",
                   "--ignore-submodules=none", before, head, "--")
    except (OSError, subprocess.SubprocessError):
        return "continue"
    if not diff.endswith(b"\0"):
        return "continue"
    changed = diff[:-1].split(b"\0")
    return "skip" if changed and all(path in allowed for path in changed) else "continue"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", default=".")
    parser.add_argument("--event", default="")
    parser.add_argument("--ref", default="")
    parser.add_argument("--release-ref", default="refs/heads/main")
    parser.add_argument("--protected", choices=["true", "false"], default="false")
    parser.add_argument("--before", default="")
    parser.add_argument("--head", default="")
    parser.add_argument("--ci-only", action="append", default=[], metavar="EXACT_PATH")
    args = parser.parse_args()
    print(release_scope(
        args.repo, event=args.event, ref=args.ref, release_ref=args.release_ref,
        protected=args.protected == "true", before=args.before, head=args.head,
        ci_only=args.ci_only,
    ))


if __name__ == "__main__":
    main()
