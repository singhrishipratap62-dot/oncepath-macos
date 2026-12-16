#!/usr/bin/env python3
"""Read-only model routing for a single Oncepath coding session."""
import argparse
import json
import platform

from coordination import live_refs, overlay
from model_fit import ADVANCED, MODELS, SOURCES, identify
from plan import intersects
from verify import read, ready


def route(tasks, board, tier, lanes, mac=True):
    _, eligible = ready(tasks, board)
    active = [tasks[key] for key in board["active"]]
    escalated = board.get("escalated", {})
    current, other, gated, busy = [], [], [], []
    mac_required = []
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
        elif not mac and task['platform'] == 'macos-arm64':
            mac_required.append(entry)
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
    elif mac_required:
        status = "needs_mac"
    else:
        status = "waiting"
    return dict(status=status, tier=tier, candidates=current, check_first=gated,
                other_tier=other, other_models=MODELS[3-tier] if other else [],
                active=board["active"], blocked=board["blocked"], busy=busy, mac_required=mac_required,
                waiting_for={k:[d for d in tasks[k]["dependencies"] if d not in board["done"]]
                             for k in board["authorized"] if k not in eligible
                             and k not in board["active"] and k not in board["blocked"]})


def select(tasks, board, lanes, model=None, mac=True, **evidence):
    _, eligible = ready(tasks, board)
    if not eligible or len(board["active"]) >= lanes:
        return {"status": "waiting" if board["authorized"] else "no_authorized_work",
                "active": board["active"], "blocked": board["blocked"]}
    preview = route(tasks, board, 1, lanes, mac)
    if preview['status'] in ('needs_mac', 'waiting'):
        return {k:v for k,v in preview.items() if k != 'tier'}
    fit = identify(model, **evidence)
    if not fit["tier"]:
        return {**fit, "guide": "planning/model-allocation/README.md"}
    return {**route(tasks, board, fit["tier"], lanes, mac), "assessment": fit}


def add_model_inputs(parser):
    parser.add_argument("model", nargs="?", help="Exact executor ID from current session metadata")
    parser.add_argument("--basis", choices=SOURCES)
    parser.add_argument("--capabilities", nargs="+", choices=sorted(ADVANCED), default=[])


def decision(tasks, board, args, refs=None, mac=None):
    if refs is not None:
        board = overlay(tasks, board, refs)
    # Two is a planning estimate. Independent clients may take any disjoint ready card.
    if mac is None:
        mac = platform.system() == "Darwin" and platform.machine() == "arm64"
    result = select(tasks, board, len(tasks), args.model, mac=mac,
                    capabilities=args.capabilities, basis=args.basis)
    result["snapshot"] = "live" if refs is not None else "local-only"
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    add_model_inputs(parser)
    parser.add_argument("--live", action="store_true", help="Include current remote reservations")
    args = parser.parse_args()
    tasks = {t["id"]: t for t in read("planning/tasks/registry.json")}
    board = read("project-state/board.json")
    try:
        result = decision(tasks, board, args, live_refs() if args.live else None)
    except ValueError as error:
        parser.error(str(error))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
