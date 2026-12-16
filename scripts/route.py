#!/usr/bin/env python3
"""Read-only model routing for a single Oncepath coding session."""
import argparse
import json
from model_fit import ADVANCED, MODELS, SOURCES, identify
from plan import intersects
from verify import read, ready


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


def select(tasks, board, lanes, model=None, **evidence):
    _, eligible = ready(tasks, board)
    if not eligible or len(board["active"]) >= lanes:
        return {"status": "waiting" if board["authorized"] else "no_authorized_work",
                "active": board["active"], "blocked": board["blocked"]}
    fit = identify(model, **evidence)
    if not fit["tier"]:
        return {**fit, "guide": "planning/model-allocation/README.md"}
    return {**route(tasks, board, fit["tier"], lanes), "assessment": fit}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model", nargs="?", help="Exact executor ID from current session metadata")
    parser.add_argument("--basis", choices=SOURCES)
    parser.add_argument("--capabilities", nargs="+", choices=sorted(ADVANCED), default=[])
    args = parser.parse_args()
    tasks = {t["id"]: t for t in read("planning/tasks/registry.json")}
    board = read("project-state/board.json")
    lanes = read("planning/sprints/schedule.json")["plans"]["Balanced"]["lanes"]
    try:
        result = select(tasks, board, lanes, args.model,
                        capabilities=args.capabilities, basis=args.basis)
    except ValueError as error:
        parser.error(str(error))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
