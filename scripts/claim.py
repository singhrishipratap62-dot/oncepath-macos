#!/usr/bin/env python3
"""Reserve one eligible task on its private branch. No task files are edited."""
import argparse
import json

from coordination import live_refs, reserve, verify_private
from plan import require
from route import add_model_inputs, decision
from verify import read


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("card")
    add_model_inputs(parser)
    args = parser.parse_args()
    try:
        verify_private()
        refs = live_refs()
        tasks = {t["id"]: t for t in read("planning/tasks/registry.json")}
        board = read("project-state/board.json")
        result = decision(tasks, board, args, refs)
        require(args.card in {t["id"] for t in result.get("candidates", [])},
                "No eligible claim. Recheck live routing, prerequisites and existing work.")
        task = tasks[args.card]
        require(task["parallel_eligible"] and not task["external"] and task["branch"] not in refs,
                "Coordinate exclusive work with the integrator.")
        require(args.card not in board.get("escalated", {}),
                "Transfers require the recorded branch and integrator handoff.")
        sha = reserve(args.card, task["branch"], refs["main"])
        print(json.dumps(dict(card=args.card, branch=task["branch"], claim=sha)))
    except ValueError as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
