#!/usr/bin/env python3
"""Inspect a worker branch from trusted main without checking out or executing the proposal."""
import argparse
import json
import os
import subprocess

from coordination import command
from plan import ROOT, require
from verify import read


def preflight(task, board, cwd=ROOT):
    key = task["id"]
    require(key in board["authorized"] and key not in board["blocked"]
            and key not in board["done"], "Outside current authorized work.")

    def git(*args):
        return command("git", *args, cwd=cwd)

    base = git("rev-parse", "--verify", "refs/remotes/origin/main^{commit}")
    require(git("rev-parse", "HEAD") == base and not git("status", "--porcelain"),
            "Review from a clean checkout of current trusted main.")
    head = git("rev-parse", "--verify", "refs/remotes/origin/" + task["branch"] + "^{commit}")
    ancestor = git("merge-base", base, head)
    require(ancestor != head, "Branch has no unmerged commits.")
    for dep in task["dependencies"]:
        sha = board["done"].get(dep)
        require(sha and len(sha) == 40 and all(c in "0123456789abcdef" for c in sha),
                "Missing predecessor evidence for " + dep)
        git("merge-base", "--is-ancestor", sha, ancestor)

    # Compare committed trees using literal path bytes. Do not invoke textconv or external diff.
    diff = subprocess.check_output(["git", "diff", "--no-ext-diff", "--no-textconv",
                                    "--no-renames", "--name-only", "-z", ancestor, head], cwd=cwd)
    paths = [os.fsdecode(p) for p in diff.split(b"\0") if p]
    primary = task["owned"][0]
    require(task["handoff"] in paths and any(
                p == primary or p.startswith(primary + "/") for p in paths),
            "Missing primary change or card handoff.")
    for path in paths:
        require(any(path == root or path.startswith(root + "/") for root in task["owned"]),
                "Out-of-scope path in proposed changes.")
        entry = git("ls-tree", head, "--", path)
        if not entry:
            require(path != task["handoff"] and path != task["owned"][0],
                    "Missing primary output or handoff.")
        else:
            require(entry.startswith(("100644 blob ", "100755 blob ")),
                    "Unexpected link, submodule or special entry.")
    return dict(status="manual_review_required", id=key, base=base, head=head,
                merge_base=ancestor, files=paths, required_checks=task["tests"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("card")
    args = parser.parse_args()
    tasks = {t["id"]: t for t in read("planning/tasks/registry.json")}
    if args.card not in tasks:
        parser.error("Unknown card")
    try:
        print(json.dumps(preflight(tasks[args.card], read("project-state/board.json")), indent=2))
    except (ValueError, subprocess.SubprocessError) as error:
        parser.error(str(error))
