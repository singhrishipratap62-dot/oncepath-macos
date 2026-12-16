# Handoff • Sprint 1 authorized

The workspace began empty. A private recoverable repository was created after verifying the owner. The [index](../README.md) explains every artifact. The [decision record](../docs/decisions/README.md) captures why the proposed product starts with one local job. Treat the target as a hypothesis until real user and hardware evidence exists.

Use [the reusable prompt and session procedure](../SESSION.md). The agent detects the active executor, looks up unfamiliar capabilities and asks for the exact model only when identity remains unclear. Use `python3 scripts/route.py --live` from clean current main after each handoff. Review [Oracle instructions](../OPENBOT.md) for remote work.

For OpenBot, use [the isolated setup](../OPENBOT.md). Canonical main and staging inbox have different histories. No automatic synchronization or merge. Only a verified, explicitly dispatched task may be claimed in staging. The trusted Mac handles [import and review](../docs/development/staging.md).

1. Fetch the private remote, compare main, check the milestone and run `make check`, `make next`. Inspect the board and check founder instructions. The founder approved A01–A10 and G01 for the next coding session. No product work was performed in the approval session.
2. Use the active model's tier. Use the verified remote task branch to reserve ordinary work and keep handoffs on the branch. Only the integrator edits shared state. Use [A01](../planning/tasks/cards/A01.md) and [A02](../planning/tasks/cards/A02.md) first. [A03](../planning/tasks/cards/A03.md) can start independently. Use the selected card’s instructions. Keep G01 as a real feasibility review.
3. Review [risks](KNOWN_ISSUES.md), especially one-window scope, Keychain continuity, model readiness and two-machine access. The Swift Testing wrapper passed an isolated generated-package check. No app or live capture was used.
4. Require [independent PR review](../docs/development/review.md). Update this file at integration with actual commit, tests, limitations and next authorized ID. A future milestone needs its own tag. Do not infer approval for launch, external messages, spending, remote models or additional data access.
