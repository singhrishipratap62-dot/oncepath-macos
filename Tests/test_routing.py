import copy
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from route import model_tier, route
from verify import read


class SessionRouting(unittest.TestCase):
    def setUp(self):
        self.tasks = {t["id"]: t for t in read("planning/tasks/registry.json")}
        self.board = dict(default="planned", authorized=[k for k,t in self.tasks.items()
                          if t["stage"] == 1], active={}, blocked={}, done={})

    def result(self, tier):
        before = copy.deepcopy(self.board)
        result = route(self.tasks, self.board, tier, 2)
        self.assertEqual(self.board, before)
        return result

    def finish(self, *keys):
        for key in keys:
            self.board["authorized"].remove(key)
            self.board["done"][key] = "1" * 40

    def test_model_names(self):
        self.assertEqual(model_tier("GPT-6.3-Astra"), 1)
        self.assertEqual(model_tier("claude-sonnet-5-5"), 2)
        self.assertEqual(model_tier("Gemini 4 Hydrogen"), 2)
        self.assertIsNone(model_tier("Unknown Pro"))
        self.assertEqual(model_tier("Other", 2), 2)
        with self.assertRaises(ValueError):
            model_tier("GPT-6.2 Sol", 1)

    def test_first_choices(self):
        self.assertEqual([t["id"] for t in self.result(1)["candidates"]], ["A03"])
        self.assertEqual([t["id"] for t in self.result(2)["candidates"]], ["A01", "A02"])

    def test_tier_two_progression(self):
        for key in ["A01", "A02", "A05", "A10"]:
            self.assertEqual(self.result(2)["candidates"][0]["id"], key)
            self.finish(key)
        result = self.result(2)
        self.assertEqual(result["status"], "switch_model")
        self.assertEqual(result["other_tier"][0]["id"], "A03")
        self.assertEqual(result["waiting_for"]["A09"], ["A06"])

    def test_tier_one_handoff(self):
        self.finish("A03")
        self.assertEqual(self.result(1)["status"], "switch_model")
        self.assertEqual(self.result(1)["other_tier"][0]["id"], "A01")

    def test_escalation_and_busy_lanes(self):
        self.board["escalated"] = {"A01": "Pending schema review"}
        self.assertEqual(self.result(1)["candidates"][0]["id"], "A01")
        self.assertEqual(self.result(2)["candidates"][0]["id"], "A02")
        self.board["active"] = {"A01": "agent-one", "A02": "agent-two"}
        self.assertEqual(self.result(1)["status"], "waiting")
        self.assertEqual(self.result(1)["busy"], ["A03"])

    def test_gates_and_end_of_scope(self):
        self.finish("A01", "A02", "A03", "A04", "A05", "A06", "A09", "A10")
        for tier in [1, 2]:
            result = self.result(tier)
            self.assertEqual(result["status"], "check_prerequisites")
            self.assertEqual([t["id"] for t in result["check_first"]], ["A07", "A08"])
        self.finish("A07", "A08")
        self.assertEqual(self.result(1)["check_first"][0]["id"], "G01")
        self.finish("G01")
        self.assertEqual(self.result(1)["status"], "no_authorized_work")

    def test_blocked_is_not_a_model_switch(self):
        self.board["blocked"] = {"A01": "platform", "A02": "review", "A03": "review"}
        self.assertEqual(self.result(1)["status"], "waiting")
        self.assertEqual(self.result(2)["status"], "waiting")
