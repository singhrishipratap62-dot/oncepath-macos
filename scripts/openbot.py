#!/usr/bin/env python3
"""Staging-only worker entry point. Never send a Git write to the project repository."""
import argparse
import json
import os
import urllib.error
import urllib.request

from coordination import REPO, command, reserve
from plan import require
from route import add_model_inputs, decision
from verify import read, ready

STAGE = "singhrishipratap62-dot/oncepath-openbot-staging"
STAGE_ID = 1498798519
URL = "https://github.com/" + STAGE + ".git"
BASE = "inbox"
WORKER = "openbot-staging"


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def metadata(repo):
    """Two fixed read-only API endpoints. Never log credentials, errors or response bodies."""
    require(repo in (REPO, STAGE), "Unexpected repository")
    token = os.environ.get("GH_TOKEN", "")
    require(token.startswith("github_pat_") and token.isascii() and token.isprintable(),
            "Supply a dedicated fine-grained GH_TOKEN via the worker secret store.")
    request = urllib.request.Request(
        "https://api.github.com/repos/" + repo,
        headers={"Accept": "application/vnd.github+json", "Authorization": "Bearer " + token})
    client = urllib.request.build_opener(urllib.request.ProxyHandler({}), NoRedirect())
    try:
        with client.open(request, timeout=15) as response:
            return response.status, json.load(response)
    except urllib.error.HTTPError as error:
        error.close()
        return error.code, {}
    except (OSError, ValueError):
        raise ValueError("GitHub metadata check failed. No access decision.") from None


def staging_identity(data):
    require(data.get("id") == STAGE_ID and data.get("full_name") == STAGE
            and data.get("private") is True and data.get("fork") is False,
            "Incorrect staging identity or visibility.")


def verify_scope(get=metadata):
    status, staging = get(STAGE)
    require(status == 200, "No verified staging access.")
    staging_identity(staging)
    require(staging.get("default_branch") == BASE, "Unexpected staging base.")
    status, _ = get(REPO)
    require(status == 404, "Cannot establish isolation. Stop and review the worker credential.")


def check_origin():
    require(command("git", "remote") == "origin", "Use a separate staging-only checkout.")
    for flags in ([], ["--push"]):
        require(command("git", "remote", "get-url", *flags, "--all", "origin") == URL,
                "Expected the staging HTTPS remote only.")


def dispatch(tasks, board):
    """An inbox copy never grants itself new tasks. Use only explicit integrator assignments.
    Mac cards are authoring only (D7). Their PRs stay on hold until the trusted Mac validates them."""
    ready(tasks, board)
    assigned = [k for k, owner in board["active"].items()
                if owner == WORKER and tasks[k]["platform"] in ("portable", "macos-arm64")
                and tasks[k]["parallel_eligible"] and not tasks[k]["external"]
                and k not in board.get("escalated", {})]
    return dict(board, authorized=assigned, active={}, blocked={}, escalated={})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("check", "next", "claim"))
    parser.add_argument("--card")
    add_model_inputs(parser)
    args = parser.parse_args()
    try:
        verify_scope()
        check_origin()
        raw = command("git", "ls-remote", "--heads", "origin")
        refs = {ref.removeprefix("refs/heads/"): sha for sha, ref in
                (line.split("\t") for line in raw.splitlines())}
        require(BASE in refs, "Missing staging inbox.")
        if args.action == "check":
            print("PASS: staging is private, project metadata returned 404, origin is staging only.")
            print("Inbox revision", refs[BASE])
            return
        require(command("git", "rev-parse", "HEAD") == refs[BASE] and
                not command("git", "status", "--porcelain"), "Start on clean current inbox.")
        tasks = {t["id"]: t for t in read("planning/tasks/registry.json")}
        board = dispatch(tasks, read("project-state/board.json"))
        result = decision(tasks, board, args, refs, mac=True)
        if args.action == "next":
            print(json.dumps(result, indent=2))
            return
        require(args.card in {c["id"] for c in result.get("candidates", [])},
                "No eligible staging assignment for this model and host.")
        branch = tasks[args.card]["branch"]
        require(branch not in refs, "Branch already reserved.")
        sha = reserve(args.card, branch, refs[BASE], base_branch=BASE)
        print(json.dumps(dict(card=args.card, branch=branch, claim=sha)))
    except ValueError as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
