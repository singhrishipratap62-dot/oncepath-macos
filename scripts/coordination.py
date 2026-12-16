"""Read private branch reservations and make one collision-safe task claim."""
import json
import re
import subprocess
import uuid

from plan import ROOT, require

REPO = "singhrishipratap62-dot/oncepath-macos"
ORIGINS = {prefix + REPO + ext for prefix in (
    "https://github.com/", "git@github.com:", "ssh://git@github.com/"
) for ext in ("", ".git")}


def command(*args, cwd=ROOT):
    try:
        return subprocess.check_output(args, cwd=cwd, text=True, stderr=subprocess.PIPE,
                                       timeout=60).strip()
    except (OSError, subprocess.SubprocessError):
        # Client diagnostics may include sensitive information.
        raise ValueError(f"{args[0]} {args[1]} failed. Check authentication, "
                         "permissions and remote refs before retrying.") from None


def live_refs():
    for flags in ([], ["--push"]):
        url = command("git", "remote", "get-url", *flags, "--all", "origin")
        require(url in ORIGINS, "Unexpected origin. Verify the private repository.")
    raw = command("git", "ls-remote", "--heads", "origin")
    refs = {}
    for line in raw.splitlines():
        sha, ref = line.split("\t")
        refs[ref.removeprefix("refs/heads/")] = sha
    require(refs.get("main") == command("git", "rev-parse", "HEAD"),
            "Use a clean checkout matching current private main for coordination.")
    require(not command("git", "status", "--porcelain"), "Preserve edits. Use a clean checkout.")
    return refs


def overlay(tasks, board, refs):
    active = dict(board["active"])
    for key in board["authorized"]:
        branch = tasks[key]["branch"]
        if branch in refs and key not in board["blocked"]:
            active.setdefault(key, f"{branch} at {refs[branch]}")
    return dict(board, active=active)


def verify_private():
    require(command("gh", "api", "--hostname", "github.com", "user", "--jq", ".login"),
            "Verify GitHub identity before reserving work.")
    data = json.loads(command("gh", "repo", "view", "github.com/" + REPO, "--json",
                              "nameWithOwner,visibility,defaultBranchRef"))
    require(data.get("nameWithOwner") == REPO and data.get("visibility") == "PRIVATE"
            and (data.get("defaultBranchRef") or {}).get("name") == "main",
            "Repository identity, privacy or base changed.")


def reserve(key, branch, base, cwd=ROOT, *, base_branch='main'):
    """Sibling commits on one designated ref. A racing second push cannot fast-forward."""
    require(re.fullmatch(r"[A-Z][0-9]{2}", key) and
            re.fullmatch(r"task/" + key.lower() + r"-[a-z0-9-]+", branch),
            "Only a designated card branch can be claimed.")
    require(re.fullmatch("[0-9a-f]{40}", base), "Expected a full base commit.")
    require(base_branch in ('main', 'inbox'), 'Unknown base branch')
    base_ref = 'refs/heads/' + base_branch

    def git(*args):
        return command("git", *args, cwd=cwd)

    require(not git("branch", "--list", branch), "Local task branch exists. Inspect handoff.")
    tree = git("rev-parse", base + "^{tree}")
    claim = git("commit-tree", tree, "-p", base, "-m", f"{key} claim {uuid.uuid4().hex}")
    ref = "refs/heads/" + branch
    git("push", "--no-follow-tags", "origin", claim + ":" + ref)
    remote = dict(reversed(line.split("\t")) for line in
                  git("ls-remote", "origin", ref, base_ref).splitlines())
    require(remote.get(ref) == claim and remote.get(base_ref) == base,
            "Claim or main changed. Reconcile the remote reservation before any edit.")
    git("switch", "-c", branch, claim)
    return claim
