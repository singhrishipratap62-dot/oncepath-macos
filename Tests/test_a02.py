import copy
import json
import subprocess
import sys
import tempfile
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

    def test_cli_rejects_invalid_fresh_coverage_and_oversized_values(self):
        tests = (
            ("fresh_tokens", "Juniper", None, "do not change source row a1"),
            ("generator", "jpeg_quality", 10**400, "generator.jpeg_quality"),
            ("generator", "canvas", "9" * 5000 + "x1", "generator.canvas"),
        )
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "cases.json"
            for section, field, value, error in tests:
                with self.subTest(section=section, field=field):
                    manifest = copy.deepcopy(self.base_manifest)
                    if value is None:
                        del manifest[section][field]
                    else:
                        manifest[section][field] = value
                    path.write_text(json.dumps(manifest), encoding="utf-8")
                    result = subprocess.run(
                        [sys.executable, str(ROOT / "benchmarks" / "validate.py"), str(path)],
                        capture_output=True,
                        text=True,
                        check=False,
                    )
                    self.assertEqual(result.returncode, 1)
                    self.assertEqual(result.stdout, "")
                    self.assertTrue(result.stderr.startswith("Manifest validation failed: "))
                    self.assertIn(error, result.stderr)
                    self.assertEqual(len(result.stderr.splitlines()), 1)

    def _run_cli(self, text, expected):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "cases.json"
            path.write_text(text, encoding="utf-8")
            result = subprocess.run(
                [sys.executable, str(ROOT / "benchmarks" / "validate.py"), str(path)],
                capture_output=True,
                text=True,
                check=False,
            )
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        self.assertTrue(result.stderr.startswith("Manifest validation failed: "))
        self.assertIn(expected, result.stderr)
        self.assertEqual(len(result.stderr.splitlines()), 1)
        self.assertNotIn("Traceback", result.stderr)
        return path

    def _duplicate_texts(self):
        base = self.base_manifest
        compact = json.dumps(base)
        source_a = json.dumps(base["sources"]["A"])
        dup_source = compact.replace(
            '"sources": {', '"sources": {"A": ' + source_a + ",", 1
        )
        dup_top = compact.replace(
            '"schema": "oncepath.benchmarks.v1"',
            '"schema": "oncepath.benchmarks.v1", "schema": "oncepath.benchmarks.v1"',
            1,
        )
        dup_nested = compact.replace(
            '"canvas":', '"canvas": [1, 1], "canvas":', 1
        )
        return {
            "source": dup_source,
            "top-level": dup_top,
            "nested": dup_nested,
        }

    def test_rejects_duplicate_json_keys_via_api(self):
        for name, text in self._duplicate_texts().items():
            with self.subTest(name=name):
                self.assertIn('"', text)
                with tempfile.TemporaryDirectory() as directory:
                    path = Path(directory) / "cases.json"
                    path.write_text(text, encoding="utf-8")
                    with self.assertRaises(validate.ManifestValidationError) as ctx:
                        validate.validate_file(path)
                    self.assertIn("Duplicate JSON object key", str(ctx.exception))

    def test_cli_rejects_duplicate_json_keys(self):
        for name, text in self._duplicate_texts().items():
            with self.subTest(name=name):
                self._run_cli(text, "Duplicate JSON object key")

    def test_cli_rejects_deeply_nested_json_cleanly(self):
        text = '{"results":' + "[" * 200000 + "]" * 200000 + "}"
        self._run_cli(text, "nested too deeply")

    def test_cli_rejects_deeply_nested_schema_cleanly(self):
        text = json.dumps(self.base_manifest).replace(
            '"oncepath.benchmarks.v1"', "[" * 100000 + "]" * 100000, 1
        )
        self._run_cli(text, "Manifest validation failed: ")

    def test_non_string_schema_error_is_short(self):
        for bad in ([[1, 2, 3]], {"a": [1] * 1000}, 7, None):
            with self.subTest(bad=type(bad).__name__):
                data = copy.deepcopy(self.base_manifest)
                data["schema"] = bad
                with self.assertRaises(validate.ManifestValidationError) as ctx:
                    validate.validate_manifest(data)
                self.assertLess(len(str(ctx.exception)), 120)
        data = copy.deepcopy(self.base_manifest)
        data["schema"] = "x" * 10000
        with self.assertRaises(validate.ManifestValidationError) as ctx:
            validate.validate_manifest(data)
        self.assertLess(len(str(ctx.exception)), 200)

    def test_rejects_malformed_generator_settings(self):
        bad_cases = [
            ("font_px", None),
            ("font_px", True),
            ("font_px", 0),
            ("font_px", -10),
            ("font_px", 30.5),
            ("left_px", False),
            ("left_px", -1),
            ("top_px", True),
            ("top_px", -1),
            ("row_step_px", 0),
            ("row_step_px", True),
            ("canvas", []),
            ("canvas", "0x1000"),
            ("canvas", "1600*1000"),
            ("background", "white"),
            ("foreground", "#12345"),
            ("font", ""),
            ("color", None),
            ("jpeg_quality", {}),
            ("jpeg_quality", True),
            ("jpeg_quality", 0.0),
            ("jpeg_quality", 1.5),
            ("jpeg_quality", float("nan")),
        ]
        for key, bad_value in bad_cases:
            with self.subTest(key=key, bad_value=bad_value):
                manifest = copy.deepcopy(self.base_manifest)
                manifest["generator"][key] = bad_value
                with self.assertRaises(validate.ManifestValidationError):
                    validate.validate_manifest(manifest)
