import copy
import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "benchmarks"))

import validate  # noqa: E402


class BenchmarkManifestValidationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.manifest_path = ROOT / "benchmarks" / "cases.json"
        cls.base_manifest = json.loads(cls.manifest_path.read_text(encoding="utf-8"))

    def test_accepts_b01_to_b10_and_f01_to_f10(self):
        counts = validate.validate_file(self.manifest_path)
        self.assertEqual(counts["cases"], 10)
        self.assertEqual(counts["faults"], 10)
        case_ids = {c["id"] for c in self.base_manifest["cases"]}
        fault_ids = {f["id"] for f in self.base_manifest["faults"]}
        self.assertEqual(case_ids, {f"B{i:02d}" for i in range(1, 11)})
        self.assertEqual(fault_ids, {f"F{i:02d}" for i in range(1, 11)})
        self.assertEqual(validate.main([str(self.manifest_path)]), 0)

    def test_rejects_duplicate_case_id(self):
        manifest = copy.deepcopy(self.base_manifest)
        manifest["cases"][1]["id"] = manifest["cases"][0]["id"]
        with self.assertRaises(validate.ManifestValidationError):
            validate.validate_manifest(manifest)

    def test_rejects_duplicate_fault_id(self):
        manifest = copy.deepcopy(self.base_manifest)
        manifest["faults"][1]["id"] = manifest["faults"][0]["id"]
        with self.assertRaises(validate.ManifestValidationError):
            validate.validate_manifest(manifest)

    def test_rejects_duplicate_source_row_id(self):
        manifest = copy.deepcopy(self.base_manifest)
        manifest["sources"]["B"][0]["id"] = manifest["sources"]["A"][0]["id"]
        with self.assertRaises(validate.ManifestValidationError):
            validate.validate_manifest(manifest)

    def test_rejects_bad_source_key(self):
        manifest = copy.deepcopy(self.base_manifest)
        manifest["cases"][0]["sources"] = ["Z"]
        with self.assertRaises(validate.ManifestValidationError):
            validate.validate_manifest(manifest)

    def test_rejects_duplicate_source_key_in_case(self):
        manifest = copy.deepcopy(self.base_manifest)
        manifest["cases"][0]["sources"] = ["A", "A"]
        with self.assertRaises(validate.ManifestValidationError):
            validate.validate_manifest(manifest)

    def test_rejects_invalid_surface(self):
        manifest = copy.deepcopy(self.base_manifest)
        manifest["cases"][0]["surface"] = "Notes"
        with self.assertRaises(validate.ManifestValidationError):
            validate.validate_manifest(manifest)

    def test_rejects_unknown_section_and_non_exclusive_all(self):
        bad_section = copy.deepcopy(self.base_manifest)
        bad_section["cases"][0]["sections"] = ["summary"]
        with self.assertRaises(validate.ManifestValidationError):
            validate.validate_manifest(bad_section)

        mixed_all = copy.deepcopy(self.base_manifest)
        mixed_all["cases"][0]["sections"] = ["all", "decision"]
        with self.assertRaises(validate.ManifestValidationError):
            validate.validate_manifest(mixed_all)

    def test_rejects_bad_fresh_token_substitution(self):
        unused_token = copy.deepcopy(self.base_manifest)
        unused_token["fresh_tokens"]["Maple"] = "Willow"
        with self.assertRaises(validate.ManifestValidationError):
            validate.validate_manifest(unused_token)

        identity_token = copy.deepcopy(self.base_manifest)
        identity_token["fresh_tokens"]["Juniper"] = "Juniper"
        with self.assertRaises(validate.ManifestValidationError):
            validate.validate_manifest(identity_token)

    def test_rejects_wrong_schema(self):
        manifest = copy.deepcopy(self.base_manifest)
        manifest["schema"] = "oncepath.benchmarks.v99"
        with self.assertRaises(validate.ManifestValidationError):
            validate.validate_manifest(manifest)
