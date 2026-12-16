#!/usr/bin/env python3
"""Read-only model routing for a single Oncepath coding session."""
import argparse
import json
import re

from plan import MODELS, intersects
from verify import read, ready


def normalize(name):
    return re.sub(r"[\s._-]+", "", name.casefold())


def model_tier(name, equivalent=None):
    aliases = {"claudefable52": 1, "fable52": 1}
    for tier, names in MODELS.items():
        for model in names:
            aliases[normalize(model)] = tier
            if model.startswith("Claude "):
                aliases[normalize(model[7:])] = tier
    known = aliases.get(normalize(name))
    if known and equivalent and known != equivalent:
        raise ValueError("A documented model cannot override its tier")
    return known or equivalent


def route(tasks, board, tier, lanes):
    _, eligible = ready(tasks, board)
    active = [tasks[key] for key in board["active"]]
    escalated = board.get("escalated", {})
    current, other, gated, busy = [], [], [], []
    for key in eligible:
        task = tasks[key]
        required = 1 if key in escalated else task["tier"]
        entry = dict(id=key, tier=required, title=task["title"],
                     card=f"planning/tasks/cards/{key}.md")
        if key in escalated:
            entry["escalation"] = escalated[key]
        if len(active) >= lanes or any(
            not (a["parallel_eligible"] and task["parallel_eligible"])
            or intersects(task, a) or (a["external"] and task["external"])
            for a in active
        ):
            busy.append(key)
        elif task["external"]:
            gated.append(dict(entry, prerequisite=task["external"]))
        elif required == tier:
            current.append(entry)
        else:
            other.append(entry)

    if not board["authorized"]:
        status = "no_authorized_work"
    elif current:
        status = "work"
    elif any(t["tier"] == tier for t in gated):
        status = "check_prerequisites"
    elif other:
        status = "switch_model"
    elif gated:
        status = "check_prerequisites"
    else:
        status = "waiting"
    return dict(status=status, tier=tier, candidates=current, check_first=gated,
                other_tier=other, other_models=MODELS[3-tier] if other else [],
                active=board["active"], blocked=board["blocked"], busy=busy,
                waiting_for={k:[d for d in tasks[k]["dependencies"] if d not in board["done"]]
                             for k in board["authorized"] if k not in eligible
                             and k not in board["active"] and k not in board["blocked"]})


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model")
    parser.add_argument("--equivalent-tier", type=int, choices=[1,2],
                        help="Only for an unlisted model with established capabilities")
    args = parser.parse_args()
    try:
        tier = model_tier(args.model, args.equivalent_tier)
    except ValueError as error:
        parser.error(str(error))
    if not tier:
        print(json.dumps(dict(status="unclassified", guide="planning/model-allocation/README.md")))
        return
    tasks = {t["id"]: t for t in read("planning/tasks/registry.json")}
    lanes = read("planning/sprints/schedule.json")["plans"]["Balanced"]["lanes"]
    print(json.dumps(route(tasks, read("project-state/board.json"), tier, lanes), indent=2))


if __name__ == "__main__":
    main()
