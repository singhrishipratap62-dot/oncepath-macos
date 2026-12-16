"""Isolation and worker lifecycle checks against synthetic GitHub responses and local Git."""
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from coordination import command, reserve, REPO
from openbot import BASE, STAGE, STAGE_ID, WORKER, check_origin, dispatch, verify_scope
from stage_snapshot import publish, snapshot_source
from verify import read


class Staging(unittest.TestCase):
    def test_access_is_closed_unless_primary_is_invisible(self):
        stage = dict(id=STAGE_ID, full_name=STAGE, private=True, fork=False, default_branch=BASE)
        def check(info, primary_code):
            replies = {STAGE: (200, info), REPO: (primary_code, {})}
            verify_scope(replies.__getitem__)

        check(stage, 404)
        for code in (200, 301, 401, 403, 429, 500):
            with self.assertRaises(ValueError):
                check(stage, code)
        for bad in (dict(private=False), dict(id=0), dict(fork=True), dict(default_branch="main")):
            with self.assertRaises(ValueError):
                check(dict(stage, **bad), 404)

    def test_wrong_push_remote_rejected(self):
        with patch("openbot.command", side_effect=["origin", "https://github.com/" + STAGE + ".git",
                                                  "https://github.com/" + REPO + ".git"]):
            with self.assertRaises(ValueError):
                check_origin()

    def test_only_explicit_ungated_assignments(self):
        tasks = {t["id"]: t for t in read("planning/tasks/registry.json")}
        board = dict(default="planned", authorized=["A01", "A02", "A03"], active={}, blocked={}, done={})
        self.assertFalse(dispatch(tasks, board)["authorized"])
        board["active"] = dict(A01=WORKER, A02=WORKER, A03="another-worker")
        # Mac cards may be authored remotely (D7).
        self.assertEqual(dispatch(tasks, board)["authorized"], ["A01", "A02"])
        self.assertEqual(board["active"]["A02"], WORKER)
        gated = dict(default="planned", authorized=["A02", "A07"], active=dict(A02=WORKER, A07=WORKER),
                     blocked={}, done=dict(A01="0" * 40, A05="0" * 40))
        # Human-gated cards never dispatch.
        self.assertEqual(dispatch(tasks, gated)["authorized"], ["A02"])

    def test_isolated_snapshot_and_proposal(self):
        with tempfile.TemporaryDirectory() as folder, patch.dict(os.environ, {
            "GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1", "GIT_ALLOW_PROTOCOL": "file",
            "GIT_AUTHOR_NAME": "Test", "GIT_AUTHOR_EMAIL": "test@example.invalid",
            "GIT_COMMITTER_NAME": "Test", "GIT_COMMITTER_EMAIL": "test@example.invalid"
        }):
            root = Path(folder)
            upstream, inbox, worker = root / "project", root / "inbox.git", root / "worker"

            def git(path, *args):
                return command("git", *args, cwd=path)

            git(root, "init", "-b", "main", "project")
            git(root, "init", "--bare", "-b", BASE, "inbox.git")
            git(upstream, "commit", "--allow-empty", "-m", "Canonical history")
            (upstream / "file").write_text("Approved fixture")
            git(upstream, "add", "file")
            git(upstream, "commit", "-m", "Trusted source")
            main = git(upstream, "rev-parse", "HEAD")
            with patch("stage_snapshot.URL", str(inbox)):
                tip = publish(main, "", upstream)
                self.assertEqual(publish(main, tip, upstream), tip)
                self.assertEqual(git(inbox, "rev-list", "--count", BASE), "1")
                self.assertEqual(git(inbox, "branch", "--format=%(refname:short)"), BASE)
                git(root, "clone", str(inbox), "worker")
                claim = reserve("A02", "task/a02-example", tip, worker, base_branch=BASE)
                self.assertEqual(git(inbox, "rev-parse", "task/a02-example"), claim)
                self.assertEqual(git(inbox, "rev-parse", BASE), tip)
                self.assertEqual(git(upstream, "rev-parse", "main"), main)
                git(upstream, "commit", "--allow-empty", "-m", "New approved source")
                newer = git(upstream, "rev-parse", "main")
                updated = publish(newer, tip, upstream)
                self.assertEqual(snapshot_source(updated, newer, upstream), newer)
                self.assertEqual(git(inbox, "rev-parse", "inbox^"), tip)
                with self.assertRaises(ValueError):
                    snapshot_source(main, newer, upstream)
                (worker / "file").write_text("Unreviewed change")
                git(worker, "commit", "-am", "Oncepath staging snapshot of " + newer)
                git(upstream, "fetch", "--no-tags", str(worker), "HEAD")
                with self.assertRaisesRegex(ValueError, "differs"):
                    snapshot_source(git(worker, "rev-parse", "HEAD"), newer, upstream)
