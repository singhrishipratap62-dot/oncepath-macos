#!/usr/bin/env python3
"""Trusted Mac only. Publish a reviewed tree to the private staging inbox, never to main."""
import argparse
import json
import re

from coordination import command, live_refs, verify_private
from openbot import BASE, STAGE, URL, staging_identity
from plan import ROOT, require

SUBJECT = "Oncepath staging snapshot of "


def snapshot_source(tip, main, cwd=ROOT):
    """Refuse unexpected worker changes to the inbox. Never check out an inbox tree."""
    def git(*args):
        return command("git", *args, cwd=cwd)

    label = git("show", "-s", "--format=%s", tip)
    source = label.removeprefix(SUBJECT)
    require(label.startswith(SUBJECT) and re.fullmatch("[0-9a-f]{40}", source),
            "Unrecognized snapshot.")
    git("merge-base", "--is-ancestor", source, main)
    require(git("rev-parse", source + "^{tree}") == git("rev-parse", tip + "^{tree}"),
            "Inbox differs from its recorded trusted source. Investigate before continuing.")
    return source


def publish(main, previous, cwd=ROOT):
    def git(*args):
        return command("git", *args, cwd=cwd)

    require(re.fullmatch("[0-9a-f]{40}", main), "Expected a trusted full revision.")
    if previous:
        require(re.fullmatch("[0-9a-f]{40}", previous), "Expected a full staging revision.")
        if snapshot_source(previous, main, cwd) == main:
            return previous
    parents = ["-p", previous] if previous else []
    tree = git("rev-parse", main + "^{tree}")
    # A new root has no canonical parents. Later parents are staging snapshots only.
    snapshot = git("commit-tree", tree, *parents, "-m", SUBJECT + main)
    ref = "refs/heads/" + BASE
    git("push", "--no-follow-tags", URL, snapshot + ":" + ref)
    require(git("ls-remote", URL, ref).split()[0] == snapshot, "Verify the staged tip.")
    return snapshot


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reviewed_sha", help="Exact reviewed private main SHA to export")
    args = parser.parse_args()
    try:
        verify_private()
        refs = live_refs()
        require(args.reviewed_sha == refs["main"], "Reviewed main changed. Inspect it again.")
        require(command("git", "ls-remote", "--get-url", URL) == URL,
                "Unexpected staging URL rewrite.")
        repo = json.loads(command("gh", "api", "repos/" + STAGE))
        staging_identity(repo)
        policy = json.loads(command("gh", "api", "repos/" + STAGE + "/actions/permissions"))
        require(policy.get("enabled") is False, "Disable staging Actions before export.")
        ref = "refs/heads/" + BASE
        branches = command("git", "ls-remote", "--heads", URL)
        previous = ""
        if branches:
            tips = {name: sha for sha, name in (s.split("\t") for s in branches.splitlines())}
            require(ref in tips and repo.get("default_branch") == BASE and "refs/heads/main" not in tips,
                    "Unexpected staging refs. Inspect before publishing.")
            previous = tips[ref]
            command("git", "fetch", "--no-tags", "--no-write-fetch-head", URL, ref)
        tip = publish(args.reviewed_sha, previous)
        print("Verified staging snapshot", tip, "from", args.reviewed_sha)
    except ValueError as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
