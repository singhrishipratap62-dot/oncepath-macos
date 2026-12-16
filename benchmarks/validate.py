"""Validate the synthetic benchmark manifest against Oncepath schema rules."""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Any

EXPECTED_SCHEMA = "oncepath.benchmarks.v1"
VALID_SURFACES = frozenset({"png", "jpeg", "TextEdit", "Preview"})
VALID_TRUTHS = frozenset({"decision", "action", "blocker", "question", "ignore"})
VALID_SECTIONS = frozenset({"decision", "action", "blocker", "question", "all"})
VALID_GROUPS = frozenset({"section", "source"})
# Upper bound (characters) for any source row text, fresh_tokens key or
# replacement, and any row text after fresh_tokens substitution. Keeps
# validation cheap and prevents unbounded str.replace growth.
MAX_ROW_TEXT_CHARS = 65536
REQUIRED_VARIANTS = frozenset({"base", "fresh", "shift"})
REQUIRED_TOP_KEYS = (
    "schema",
    "status",
    "results",
    "language",
    "generator",
    "fresh_tokens",
    "sources",
    "cases",
    "faults",
    "adversarial_rows",
)
REQUIRED_GENERATOR_KEYS = (
    "canvas",
    "background",
    "foreground",
    "font",
    "font_px",
    "left_px",
    "top_px",
    "row_step_px",
    "jpeg_quality",
    "color",
    "variants",
)


class ManifestValidationError(ValueError):
    """Raised when a benchmark manifest violates schema or domain invariants."""


def _safe(value: Any) -> str:
    """Bounded, recursion-safe text for error messages (never reprs containers)."""
    if isinstance(value, str):
        text = repr(value[:80])
        return text + "..." if len(value) > 80 else text
    return f"<{type(value).__name__}>"


def _clip(value: str) -> str:
    return value if len(value) <= 80 else value[:80] + "..."


def _require_non_empty_str(value: Any, label: str) -> str:
    if not isinstance(value, str) or not value.strip():
        raise ManifestValidationError(f"{_clip(label)} must be a non-empty string")
    return value


def _require_dict(value: Any, label: str) -> dict[str, Any]:
    if not isinstance(value, dict):
        raise ManifestValidationError(f"{_clip(label)} must be an object")
    return value


def _require_list(value: Any, label: str) -> list[Any]:
    if not isinstance(value, list):
        raise ManifestValidationError(f"{_clip(label)} must be a list")
    return value


def _require_int(value: Any, label: str, *, minimum: int = 0) -> int:
    if isinstance(value, bool) or not isinstance(value, int):
        raise ManifestValidationError(f"{_clip(label)} must be an integer")
    if value < minimum:
        raise ManifestValidationError(f"{_clip(label)} must be >= {minimum}")
    return value


def _require_unit_number(value: Any, label: str) -> None:
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        raise ManifestValidationError(f"{_clip(label)} must be a finite number")
    if not 0 < value <= 1:
        raise ManifestValidationError(f"{_clip(label)} must be in (0.0, 1.0]")


def _validate_generator(raw: Any) -> None:
    generator = _require_dict(raw, "generator")
    for key in REQUIRED_GENERATOR_KEYS:
        if key not in generator:
            raise ManifestValidationError(f"generator missing required key: {key}")

    canvas = _require_non_empty_str(generator["canvas"], "generator.canvas")
    canvas_match = re.fullmatch(r"([0-9]{1,10})x([0-9]{1,10})", canvas)
    if not canvas_match or any(
        not 1 <= int(dimension) <= 2_147_483_647 for dimension in canvas_match.groups()
    ):
        raise ManifestValidationError(
            "generator.canvas must be '<width>x<height>' with dimensions in 1..2147483647"
        )

    for color_key in ("background", "foreground"):
        color_val = _require_non_empty_str(
            generator[color_key], f"generator.{color_key}"
        )
        if not re.fullmatch(r"#[0-9A-Fa-f]{6}", color_val):
            raise ManifestValidationError(
                f"generator.{color_key} must be a #RRGGBB hex color"
            )

    _require_non_empty_str(generator["font"], "generator.font")
    _require_non_empty_str(generator["color"], "generator.color")
    _require_int(generator["font_px"], "generator.font_px", minimum=1)
    _require_int(generator["left_px"], "generator.left_px", minimum=0)
    _require_int(generator["top_px"], "generator.top_px", minimum=0)
    _require_int(generator["row_step_px"], "generator.row_step_px", minimum=1)
    _require_unit_number(generator["jpeg_quality"], "generator.jpeg_quality")

    variants = _require_dict(generator["variants"], "generator.variants")
    missing_variants = REQUIRED_VARIANTS - set(variants)
    if missing_variants:
        raise ManifestValidationError(
            f"generator.variants missing required entries: {sorted(missing_variants)}"
        )
    for name, desc in variants.items():
        _require_non_empty_str(name, "generator.variants key")
        _require_non_empty_str(desc, f"generator.variants[{_safe(name)}]")


def _validate_sources(raw: Any) -> tuple[set[str], dict[str, str]]:
    sources = _require_dict(raw, "sources")
    if not sources:
        raise ManifestValidationError("sources must not be empty")

    row_texts: dict[str, str] = {}

    for source_key, raw_rows in sources.items():
        _require_non_empty_str(source_key, "sources key")
        rows = _require_list(raw_rows, f"sources[{_safe(source_key)}]")
        if not rows:
            raise ManifestValidationError(f"sources[{_safe(source_key)}] must not be empty")

        for idx, raw_row in enumerate(rows):
            row = _require_dict(raw_row, f"sources[{_safe(source_key)}][{idx}]")
            row_id = _require_non_empty_str(
                row.get("id"), f"sources[{_safe(source_key)}][{idx}].id"
            )
            if row_id in row_texts:
                raise ManifestValidationError(f"Duplicate source row id: {_safe(row_id)}")

            row_text = _require_non_empty_str(
                row.get("text"), f"sources[{_safe(source_key)}][{idx}].text"
            )
            if len(row_text) > MAX_ROW_TEXT_CHARS:
                raise ManifestValidationError(
                    f"sources[{_safe(source_key)}][{idx}].text exceeds "
                    f"{MAX_ROW_TEXT_CHARS} characters"
                )
            row_texts[row_id] = row_text

            truth = _require_non_empty_str(
                row.get("truth"), f"sources[{_safe(source_key)}][{idx}].truth"
            )
            if truth not in VALID_TRUTHS:
                raise ManifestValidationError(
                    f"Invalid truth value {_safe(truth)} in row {_safe(row_id)}"
                )

    return set(sources), row_texts


def _validate_fresh_tokens(raw: Any, row_texts: dict[str, str]) -> None:
    tokens = _require_dict(raw, "fresh_tokens")
    if not tokens:
        raise ManifestValidationError("fresh_tokens must not be empty")

    seen_replacements: set[str] = set()
    for original, replacement in tokens.items():
        orig = _require_non_empty_str(original, "fresh_tokens key")
        repl = _require_non_empty_str(replacement, f"fresh_tokens[{_safe(orig)}]")
        if len(orig) > MAX_ROW_TEXT_CHARS:
            raise ManifestValidationError(
                f"fresh_tokens key exceeds {MAX_ROW_TEXT_CHARS} characters"
            )
        if len(repl) > MAX_ROW_TEXT_CHARS:
            raise ManifestValidationError(
                f"fresh_tokens[{_safe(orig)}] replacement exceeds "
                f"{MAX_ROW_TEXT_CHARS} characters"
            )
        if orig == repl:
            raise ManifestValidationError(
                f"fresh_tokens[{_safe(orig)}] must map to a distinct value"
            )
        if repl in seen_replacements:
            raise ManifestValidationError(
                f"Duplicate fresh_tokens replacement value: {_safe(repl)}"
            )
        seen_replacements.add(repl)
        if not any(orig in text for text in row_texts.values()):
            raise ManifestValidationError(
                f"fresh_tokens key {_safe(orig)} does not appear in any source row"
            )

    overlap = set(tokens) & seen_replacements
    if overlap:
        raise ManifestValidationError(
            f"fresh_tokens keys and replacements overlap: {_safe(', '.join(sorted(overlap)))}"
        )

    # No replacement may contain any key, so substitutions cannot chain.
    for original, replacement in tokens.items():
        if any(key in replacement for key in tokens):
            raise ManifestValidationError(
                f"fresh_tokens[{_safe(original)}] replacement contains a fresh_tokens key"
            )

    for row_id, text in row_texts.items():
        fresh = text
        for original, replacement in tokens.items():
            projected = len(fresh) + fresh.count(original) * (
                len(replacement) - len(original)
            )
            if projected > MAX_ROW_TEXT_CHARS:
                raise ManifestValidationError(
                    f"fresh_tokens expand source row {_safe(row_id)} beyond "
                    f"{MAX_ROW_TEXT_CHARS} characters"
                )
            fresh = fresh.replace(original, replacement)
        if fresh == text:
            raise ManifestValidationError(
                f"fresh_tokens do not change source row {_safe(row_id)}"
            )


def _validate_cases(raw: Any, valid_source_keys: set[str]) -> set[str]:
    cases = _require_list(raw, "cases")
    if not cases:
        raise ManifestValidationError("cases must not be empty")

    seen_ids: set[str] = set()
    for idx, raw_case in enumerate(cases):
        case = _require_dict(raw_case, f"cases[{idx}]")
        case_id = _require_non_empty_str(case.get("id"), f"cases[{idx}].id")
        if case_id in seen_ids:
            raise ManifestValidationError(f"Duplicate case id: {_safe(case_id)}")
        seen_ids.add(case_id)

        surface = _require_non_empty_str(case.get("surface"), f"cases[{_safe(case_id)}].surface")
        if surface not in VALID_SURFACES:
            raise ManifestValidationError(
                f"Invalid surface {_safe(surface)} in case {_safe(case_id)}"
            )

        case_sources = _require_list(case.get("sources"), f"cases[{_safe(case_id)}].sources")
        if not case_sources:
            raise ManifestValidationError(f"cases[{_safe(case_id)}].sources must not be empty")
        seen_case_sources: set[str] = set()
        for src in case_sources:
            src_key = _require_non_empty_str(src, f"cases[{_safe(case_id)}].sources item")
            if src_key not in valid_source_keys:
                raise ManifestValidationError(
                    f"Unknown source key {_safe(src_key)} in case {_safe(case_id)}"
                )
            if src_key in seen_case_sources:
                raise ManifestValidationError(
                    f"Duplicate source key {_safe(src_key)} in case {_safe(case_id)}"
                )
            seen_case_sources.add(src_key)

        _require_non_empty_str(case.get("request"), f"cases[{_safe(case_id)}].request")

        sections = _require_list(case.get("sections"), f"cases[{_safe(case_id)}].sections")
        if not sections:
            raise ManifestValidationError(f"cases[{_safe(case_id)}].sections must not be empty")
        seen_sections: set[str] = set()
        for sec in sections:
            sec_name = _require_non_empty_str(sec, f"cases[{_safe(case_id)}].sections item")
            if sec_name not in VALID_SECTIONS:
                raise ManifestValidationError(
                    f"Invalid section {_safe(sec_name)} in case {_safe(case_id)}"
                )
            if sec_name in seen_sections:
                raise ManifestValidationError(
                    f"Duplicate section {_safe(sec_name)} in case {_safe(case_id)}"
                )
            seen_sections.add(sec_name)
        if "all" in seen_sections and len(sections) != 1:
            raise ManifestValidationError(
                f"Section 'all' must be exclusive in case {_safe(case_id)}"
            )

        group = _require_non_empty_str(case.get("group"), f"cases[{_safe(case_id)}].group")
        if group not in VALID_GROUPS:
            raise ManifestValidationError(f"Invalid group {_safe(group)} in case {_safe(case_id)}")

    return seen_ids


def _validate_faults(raw: Any, case_ids: set[str]) -> set[str]:
    faults = _require_list(raw, "faults")
    if not faults:
        raise ManifestValidationError("faults must not be empty")

    seen_ids: set[str] = set()
    for idx, raw_fault in enumerate(faults):
        fault = _require_dict(raw_fault, f"faults[{idx}]")
        fault_id = _require_non_empty_str(fault.get("id"), f"faults[{idx}].id")
        if fault_id in seen_ids or fault_id in case_ids:
            raise ManifestValidationError(f"Duplicate fault id: {_safe(fault_id)}")
        seen_ids.add(fault_id)
        _require_non_empty_str(fault.get("inject"), f"faults[{_safe(fault_id)}].inject")
        _require_non_empty_str(fault.get("require"), f"faults[{_safe(fault_id)}].require")

    return seen_ids


def validate_manifest(data: Any) -> dict[str, int]:
    """Validate an in-memory benchmark manifest and return summary counts."""
    manifest = _require_dict(data, "manifest")
    for key in REQUIRED_TOP_KEYS:
        if key not in manifest:
            raise ManifestValidationError(f"manifest missing required key: {key}")

    if manifest["schema"] != EXPECTED_SCHEMA:
        raise ManifestValidationError(
            f"Unsupported schema {_safe(manifest['schema'])}; expected {_safe(EXPECTED_SCHEMA)}"
        )
    _require_non_empty_str(manifest["status"], "status")
    _require_list(manifest["results"], "results")
    _require_non_empty_str(manifest["language"], "language")

    _validate_generator(manifest["generator"])
    valid_source_keys, row_texts = _validate_sources(manifest["sources"])
    _validate_fresh_tokens(manifest["fresh_tokens"], row_texts)
    case_ids = _validate_cases(manifest["cases"], valid_source_keys)
    fault_ids = _validate_faults(manifest["faults"], case_ids)

    adversarial_rows = _require_list(manifest["adversarial_rows"], "adversarial_rows")
    for idx, row in enumerate(adversarial_rows):
        _require_non_empty_str(row, f"adversarial_rows[{idx}]")

    return {
        "sources": len(valid_source_keys),
        "rows": len(row_texts),
        "cases": len(case_ids),
        "faults": len(fault_ids),
    }


def _reject_duplicate_keys(pairs: list[tuple[str, Any]]) -> dict[str, Any]:
    """JSON object hook that refuses repeated keys at any depth."""
    result: dict[str, Any] = {}
    for key, value in pairs:
        if key in result:
            raise ManifestValidationError(
                f"Duplicate JSON object key {json.dumps(key)[:80]}"
            )
        result[key] = value
    return result


def validate_file(path: Path) -> dict[str, int]:
    """Load and validate a JSON benchmark manifest file."""
    try:
        raw = json.loads(
            path.read_text(encoding="utf-8"),
            object_pairs_hook=_reject_duplicate_keys,
        )
    except ManifestValidationError:
        raise
    except RecursionError as exc:
        raise ManifestValidationError(
            f"Manifest {path} is nested too deeply to parse"
        ) from exc
    except OSError as exc:
        raise ManifestValidationError(f"Unable to read manifest {path}: {_safe(str(exc))}") from exc
    except json.JSONDecodeError as exc:
        raise ManifestValidationError(f"Invalid JSON in {path}: {exc}") from exc
    except ValueError as exc:
        raise ManifestValidationError(f"Unable to decode manifest {path}") from exc
    try:
        return validate_manifest(raw)
    except RecursionError as exc:
        raise ManifestValidationError(
            f"Manifest {path} is nested too deeply to validate"
        ) from exc
    except MemoryError as exc:
        raise ManifestValidationError(
            f"Manifest {path} exhausted memory during validation"
        ) from exc


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Validate Oncepath synthetic benchmark case manifest."
    )
    parser.add_argument(
        "manifest",
        nargs="?",
        type=Path,
        default=Path(__file__).resolve().parent / "cases.json",
        help="Path to benchmark manifest JSON (defaults to benchmarks/cases.json).",
    )
    args = parser.parse_args(argv)
    try:
        counts = validate_file(args.manifest)
    except ManifestValidationError as exc:
        print(f"Manifest validation failed: {exc}", file=sys.stderr)
        return 1

    print(
        f"Validated {EXPECTED_SCHEMA}: {counts['sources']} sources "
        f"({counts['rows']} rows), {counts['cases']} cases, {counts['faults']} faults."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
