"""Offline coding capability checks. Model selection and inference stay with the host."""
import json
import os
import re
from pathlib import Path

CATALOG = Path(__file__).resolve().parents[1] / "planning/model-allocation/profiles.json"
BASE = {"coding", "tools"}
ADVANCED = BASE | {"complex-engineering", "sustained-reasoning"}
SOURCES = ("host-description", "provider-docs", "reviewed-work")
# These are routing choices or incomplete family labels, not resolved executor IDs.
UNRESOLVED = {"", "auto", "automatic", "default", "latest", "unknown", "router",
              "opus", "sonnet", "haiku", "codex", "gemini", "claude", "gpt",
              "gpt-6-2", "gemini-4", "claude-code", "antigravity", "openbot", "hermes"}


def normalize(name):
    # Preserve version boundaries. GPT-6.3 and GPT-63 must not collide.
    return re.sub(r"[ ._-]+", "-", name.strip().casefold())


def tier_for(capabilities):
    facts = set(capabilities)
    if facts - ADVANCED:
        raise ValueError("Unsupported capability")
    if ADVANCED <= facts:
        return 1
    if BASE <= facts:
        return 2
    return None


def catalog():
    by_id, examples = {}, {1: [], 2: []}
    for item in json.loads(CATALOG.read_text(encoding="utf-8"))["profiles"]:
        tier = tier_for(item["capabilities"])
        if not tier or not item["source"].startswith("https://"):
            raise ValueError("Incomplete profile")
        examples[tier].append(item["name"])
        for label in [item["name"], *item["aliases"]]:
            for prefix in ("", item["provider"] + "/"):
                key = prefix + normalize(label)
                if key in by_id or key in UNRESOLVED:
                    raise ValueError("Duplicate or ambiguous profile " + key)
                by_id[key] = item
    return by_id, examples


PROFILES, MODELS = catalog()


def identify(model=None, *, capabilities=(), basis=None, environ=None):
    """Return a routing decision from current-turn data only. Never read client logs."""
    env = os.environ if environ is None else environ
    # The host may supply this for a single invocation. Provider settings are defaults.
    supplied = env.get("ONCEPATH_SESSION_MODEL", "")
    names = [m.strip() for m in (model, supplied) if m and m.strip()]
    keys = [normalize(m) for m in names]
    ambiguous = {"status": "needs_identity", "tier": None}
    if not keys or any(k.split("/")[-1] in UNRESOLVED for k in keys):
        return ambiguous
    if any(len(m) > 160 or not m.isprintable() for m in names):
        return ambiguous
    # Disagreeing current-turn sources require resolution, never a silent upgrade.
    profiles = [PROFILES.get(k) for k in keys]
    if len(set(keys)) > 1 and (not all(profiles) or profiles[0] != profiles[1]):
        return ambiguous
    item = profiles[0]
    if item:
        if capabilities or basis:
            raise ValueError("A capability report cannot override a reviewed profile")
        facts = item["capabilities"]
        return dict(tier=tier_for(facts), model=item["name"], capabilities=facts,
                    basis=item["source"])
    if not capabilities or basis not in SOURCES:
        return dict(status="needs_capabilities", tier=None)
    tier = tier_for(capabilities)
    if not tier:
        return dict(status="insufficient_evidence", tier=None)
    return dict(tier=tier, capabilities=sorted(set(capabilities)), basis=basis)
