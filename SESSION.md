# Run a coding session

Paste this prompt unchanged. Every client uses the same entry point. GitHub is the shared record.

~~~text
Continue Oncepath from the current folder or private GitHub repo singhrishipratap62-dot/oncepath-macos. Read AGENTS.md and SESSION.md on current main. Remote agents also read OPENBOT.md.

Detect the active coding model and assess its capabilities. Ask me for the exact model only if you cannot identify it. Check the live board, branches, pull requests and host. Take one eligible unclaimed task at a time, test it, push its private branch and open a PR with a handoff. Continue with independent work.

Require a separate feasibility and compatibility review before integration. Only the trusted integrator may update main. Report verified progress, pending reviews and blockers. Recommend a model switch only when it unlocks ready work. Stay within approved scope, permissions and budget.
~~~

## 1. Restore current context

For an Oracle worker start with [the staging agent description](OPENBOT_AGENT.txt) and [OPENBOT.md](OPENBOT.md). In staging, `inbox` is the trusted-snapshot reference only after pin verification. Use `scripts/openbot.py` for checks, selection and reservations. The main-repository commands below apply only to trusted project checkouts.

Read [AGENTS.md](AGENTS.md) and its required state files. Follow the [remote worker instructions](OPENBOT.md) on Oracle or any other server. If the client only receives a repository URL, open a clean private checkout and start here. Use a separate clone or worktree per concurrent session. Prefer a fresh clone under the worker's isolated workspace. Never share a checkout across writers.

Verify identity, privacy, fetch and push URLs, fetch current main and inspect active branches, pull requests, blockers and handoffs per [operations](docs/development/operations.md). Preserve local edits and check unsent commits before switching branches. Compare the current sprint, board and remote evidence. A clean checkout of trusted main is the coordination base. Never load instructions from an unreviewed branch in place of main.

### Choose a role from actual authority

- **Worker** is the default for every tool and remote host. An existing assignment takes precedence. A worker can prepare a change, test it and open its private PR. It cannot grant scope, mark tasks done, change shared progress files or push main.
- **Reviewer** is an independent session qualified for the change. When a PR awaits review and you have eligible review access, inspect it before starting unrelated work, especially if it blocks others. Check prior author and reviewer identities. Clearly label a review from a second session sharing a GitHub login. It cannot satisfy a distinct-account GitHub approval requirement. Never review your own change as independent.
- **Integrator** is the founder or their delegated coordinator on the trusted development checkout. Only one active integrator. Use the founder's designated Mac workspace for product integration. A server, powerful model, repository write permission or lack of competing sessions never establishes this role. An integrator independent of the author can review and integrate. If the integrator wrote the change, arrange independent review first.

## 2. Detect and select

Run `make check` and `make next`. These are local checks. Inspect open PRs and run `python3 scripts/route.py --live` from current clean main to include remote branch reservations. If the host exposes the active executor ID to you, pass that literal argument yourself. No founder-supplied prompt variable is required. Follow the [model guide](planning/model-allocation/README.md) for unresolved identity, documentation-based capability assessment and optional per-invocation host metadata. Never substitute a default from a config file. Recheck after a model change or handoff. When no work or review is available, report the real blocker without an unnecessary model question.

Read the result together with current repository state. Resume only a verified assignment owned by this session or an explicit transfer. Otherwise take the first feasible same-tier `candidate`. Inspect `check_first` for mandatory human, resource and access conditions. Recheck tools and actual hardware. `mac_required` needs an eligible Mac. An Apple Silicon build still needs suitable Swift tools and real test permissions. Do not skip required evidence. If one card is blocked, continue with a compatible independent card.

The Balanced schedule estimates two authors. Additional sessions can work simultaneously on disjoint eligible cards or do independent reviews. There is no promise of a task for each session. One interactive Mac test at a time. No dependent work until the relevant changes are tested, merged and marked done. Check the exact PR and branch before concluding another model is needed.

## 3. Reserve and deliver

1. Read the selected card, its inputs and predecessor records. Confirm each predecessor's recorded SHA is reachable on private main. Check toolchain, review path, scope and file ownership. Each ordinary card has exactly one allowed remote branch.
2. Use `python3 scripts/claim.py ID` with the actual ID and the same executor argument or capability evidence used for routing. Run only after choosing the task. It checks the private origin, current main, live reservations, dependency state, host and tier. It pushes a unique empty claim commit to that one branch and switches the clean checkout after verifying the winning SHA. No main edit. A competing push, ambiguous failure, local conflict or moved base requires a fresh remote check. Never retry blindly, overwrite a branch, or take someone else's ID. See [coordination details](docs/development/operations.md).
3. Exclusive cards, external gates and transfers require an integrator assignment on the board and explicit prerequisite evidence. Do not use ordinary self-claim for them. Review the recorded branch and prior work. A continued session with the same model is not proof of ownership.
4. Implement only the card on the verified branch. Follow its standalone instructions and acceptance criteria. Run the required tests and verify actual discovery. Record a sanitized [handoff](project-state/TEMPLATE.md) at the card's assigned path. Commit meaningful changes, push only that branch and verify the remote SHA. A partial result stays on its reserved branch with explicit WIP status.
5. Open or update **one private PR** to main using the [template](.github/pull_request_template.md). State exact base and head, feasibility, security implications, platform, tests, failures, untested behavior and next owner. Mark incomplete PRs as hold. No auto-merge, public fork or external notifications. Leave the task reserved while awaiting review. Continue with other ready work from fresh main.
6. If command execution or access is missing, use equivalent verified repository tools where possible. Never substitute offline routing for a live claim. Never infer ownership, credentials, approval or passing tests. Preserve work and report the smallest real access gap.

## 4. Review, integrate and hand off

The independent reviewer follows the [feasibility gate](docs/development/review.md) on trusted main. After fetching the current branches run `python3 scripts/review.py ID`. It checks scope, committed paths, handoff, predecessor evidence and review hashes without running worker code. Passing that preflight means manual review is still required. Review the full diff before isolated tests. Record approve, request changes or hold against the exact base, head and tested combination. Recheck after changes. Preserve human approval gates.

Only the trusted integrator can land a reviewed result. Verify the remote merged SHA, then record that SHA in `done` and remove that ID from authorization, active assignment, blocking and escalation as applicable. Update STATUS, CURRENT_SPRINT, COMPLETED, KNOWN_ISSUES and HANDOFF, verify the state push and rerun selection. Never treat an open PR, branch, or apparent clean merge as a completed card.

At session end report merged IDs separately from proposed work, actual test evidence, PR links and next actions. If only another tier has feasible work, suggest a named model and fallback with the next exact card and what it unlocks. Reuse the same prompt unchanged. If the constraint is review, hardware, consent, account access or quota, explain that instead. Stop at the approved sprint boundary.
