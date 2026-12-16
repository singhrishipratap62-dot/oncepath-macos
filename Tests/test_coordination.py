"""Run two workers against a disposable local Git remote, never the real project."""
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from coordination import command, overlay, reserve
from review import preflight
from route import select
from verify import read


class Coordination(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tasks = {t["id"]: t for t in read("planning/tasks/registry.json")}

    def setUp(self):
        self.board = dict(default="planned", authorized=["A01", "A02", "A03"],
                          active={}, blocked={}, done={})

    def test_automatic_host_and_portable_work(self):
        for model, key in [("Claude Opus 5.5", "A03"), ("GPT-6.2 Sol", "A02")]:
            choice = select(self.tasks, self.board, 4, mac=False,
                            environ={"ONCEPATH_SESSION_MODEL": model})
            self.assertEqual([c["id"] for c in choice["candidates"]], [key])
            self.assertEqual(choice["mac_required"][0]["id"], "A01")
        self.board["authorized"] = ["A01"]
        self.assertEqual(select(self.tasks, self.board, 4, mac=False)["status"], "needs_mac")
        self.board["authorized"] = []
        self.assertEqual(select(self.tasks, self.board, 4)["status"], "no_authorized_work")

    def test_live_branch_claims(self):
        refs = {self.tasks[k]["branch"]: "2"*40 for k in ("A01", "A03")}
        state = overlay(self.tasks, self.board, refs)
        self.assertEqual(self.board["active"], {})
        self.assertEqual(set(state["active"]), {"A01", "A03"})
        result = select(self.tasks, state, 4, "GPT-6.2 Sol", environ={})
        self.assertEqual([c["id"] for c in result["candidates"]], ["A02"])
        refs[self.tasks["A02"]["branch"]] = "3"*40
        self.assertEqual(select(self.tasks, overlay(self.tasks, self.board, refs), 4)["status"],
                         "waiting")

    def test_competing_clones_and_independent_review(self):
        with tempfile.TemporaryDirectory() as folder, patch.dict(os.environ, {
            "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_ALLOW_PROTOCOL": "file", "GIT_AUTHOR_NAME": "Test",
            "GIT_AUTHOR_EMAIL": "test@example.invalid", "GIT_COMMITTER_NAME": "Test",
            "GIT_COMMITTER_EMAIL": "test@example.invalid"
        }):
            parent = Path(folder)
            first, second, reviewer = (parent / name for name in ["one", "two", "review"])
            git = lambda path, *args: command("git", *args, cwd=path)
            git(parent, "init", "--bare", "-b", "main", "remote")
            git(parent, "clone", "remote", "one")
            git(first, "commit", "--allow-empty", "-m", "Empty fixture")
            git(first, "push", "origin", "main")
            git(parent, "clone", "remote", "two")
            git(parent, "clone", "remote", "review")
            base = git(first, "rev-parse", "HEAD")
            task = self.tasks["A02"]
            branch = task["branch"]
            winner = reserve("A02", branch, base, first)
            with self.assertRaises(ValueError):
                reserve("A02", branch, base, second)
            self.assertEqual(git(parent / "remote", "rev-parse", branch), winner)
            reserve("A03", self.tasks["A03"]["branch"], base, second)
            git(reviewer, "fetch", "origin")
            with self.assertRaisesRegex(ValueError, "Missing primary"):
                preflight(task, self.board, reviewer)
            for file in [task["owned"][0], task["handoff"]]:
                p = first / file
                p.parent.mkdir(parents=True, exist_ok=True)
                p.write_text("Synthetic only\n")
            git(first, "add", "--", task["owned"][0], task["handoff"])
            git(first, "commit", "-m", "Create synthetic changes")
            git(first, "push", "origin", branch)
            git(reviewer, "fetch", "origin")
            report = preflight(task, self.board, reviewer)
            self.assertEqual(report["status"], "manual_review_required")
            self.assertEqual(report["head"], git(first, "rev-parse", "HEAD"))
            (first / "outside.txt").write_text("Unexpected change\n")
            git(first, "add", "outside.txt")
            git(first, "commit", "-m", "Exercise rejection")
            git(first, "push", "origin", branch)
            git(reviewer, "fetch", "origin")
            with self.assertRaisesRegex(ValueError, "Out-of-scope"):
                preflight(task, self.board, reviewer)
            self.assertEqual(git(parent / "remote", "rev-parse", "main"), base)
            self.assertFalse((reviewer / task["owned"][0]).exists())
