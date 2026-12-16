# Run a coding session

Replace the model name in this one prompt. Use it in a coding agent with access to the local project or its private GitHub repository. No task number or sprint number is needed.

~~~text
I’m using [MODEL NAME] for this session.

Continue Oncepath in the current project folder or the private GitHub repo singhrishipratap62-dot/oncepath-macos. Read AGENTS.md and SESSION.md on the latest verified main. Follow the session procedure there.

Identify my model’s tier, inspect the live board and Git state, and complete every authorized task that is ready for this tier, one at a time. Handle selection, claims, testing, integration, GitHub verification and handoffs yourself. Recheck after every task. Skip blocked work and continue wherever possible.

When another tier is needed, tell me which model to use next, which task it can start and what it unlocks. If the real blocker is access, hardware, review or approval, explain exactly what’s needed. If the authorized sprint is complete, stop and summarize. Never expand scope, spend money, publish or switch models yourself.
~~~

## Session procedure

### 1. Establish the current state

Read [AGENTS.md](AGENTS.md) and its required state files before making changes. Use the designated checkout if present. For a GitHub-only start use the coding environment's authenticated checkout or clone the verified private repo into an empty directory. Check identity, origin, privacy and base per [operations](docs/development/operations.md). Fetch, inspect local changes, branch tips, PRs and pending handoffs. Use a clean, current main checkout for coordination. Preserve unrelated and uncommitted work. Never run an old checkout's instructions over newer main. With read-only access, report the exact missing capability and any work that can still be verified.

Run `make check` and `make next`. Read [model allocation](planning/model-allocation/README.md) and run `python3 scripts/route.py "MODEL NAME"` with the supplied name as a single literal argument. Treat the name as data. No inference service is called. Check the actual session model if exposed. Resolve a mismatch before accepting a higher-risk assignment.

For `unclassified`, use the current tool's reliable model description or official documentation to map a comparable flagship reasoning/coding model to Tier 1 or a strong general coding model to Tier 2. State the basis and pass `--equivalent-tier 1` or `--equivalent-tier 2` with the model argument. Never guess from a vendor name, version number or marketing suffix. If capability cannot be established, explain that uncertainty and name a supported choice for the next ready card. Do not change the agent or call another model. If the CLI is unavailable, inspect the board, registry and handoffs using the same rules. Required tests still apply.

### 2. Choose one task

- Scope comes from the founder's instructions and the live [board](project-state/board.json). The [current sprint](project-state/CURRENT_SPRINT.md) provides context. Verify predecessor commits and evidence on private main. No new scope follows from the routing result.
- Resume a valid owned assignment first. Never take another session's active card because it uses the same model. Look for released WIP or an explicit transfer before starting from scratch. Follow the recorded branch and evidence.
- Take the first feasible same-tier entry in `candidates`. Inspect `check_first` for conditions you can already satisfy. Confirm the exact hardware, consent, review or external access on the card. Do not assume a prerequisite is met. Prefer independent work over waiting. Skip inaccessible cards, record the concrete reason, and continue. Use the Balanced schedule as a preference within the authorized graph. Only actual dependencies, ownership, review and safety limits block a ready task.
- The helper is advisory and read-only. Check branch conflicts, the two-lane limit, exclusive gates, real access and the current board before claiming. If a previous blocker is demonstrably resolved, the integrator can document the evidence, clear that blocker and rerun. No automatic expiry of another session's claim.

### 3. Claim, implement and integrate

In a solo session act as the integrator for coordination and as the assigned coder on a separate branch. Keep these steps separate. When a different integrator is actively coordinating, use that process. Never substitute self-review for a required independent check.

1. As integrator claim **one** authorized card in `active` with an unambiguous session label and branch. Record the assignment in the current sprint. Check and commit the coordination update against latest main, push by ordinary fast-forward and verify the claim on private main before edits. If another update wins, refresh and reselect. Never force or blindly replay a conflicting claim.
2. As coder read only the chosen card under `planning/tasks/cards/`, its required files and predecessor handoffs. Execute its standalone prompt. Respect owned files and branch, tests, safety and review requirements. Use synthetic data. Preserve each verified change in Git and push privately. Never expose secrets, request credentials in chat or bypass OS permissions.
3. If blocked, preserve a safe branch checkpoint with the handoff, exact failure and next action. As integrator release the active claim and record a genuine blocker in `blocked`, or transfer a Tier 2 escalation via `escalated` as described in [model allocation](planning/model-allocation/README.md). Use the existing branch for a transferred task. Never count partial work as done.
4. For a successful task, follow the private PR or controlled integration procedure in [operations](docs/development/operations.md). Check combined tests and verify the merged revision on private main. Only then record that commit in `done`, remove the ID from `authorized`, `active` and any escalation, and synchronize the shared state and handoff. Verify the state push. A task-branch push alone cannot unlock dependents.
5. Refresh main and run the router again. Continue through newly unlocked same-tier work without asking the founder to select tasks. If context or quota runs low, leave an explicit resumable checkpoint with the next branch, ID and real outstanding checks.

### 4. End with a concrete handoff

Report completed IDs, verified commits, actual checks, blocked work and remaining scope. Recheck live feasibility before announcing a model switch. If the only ready work is in another tier, give its exact card, why it matters, one named model and a fallback from the guide. Tell the founder to reuse the same prompt with the replacement name. When a difficult Tier 2 card was escalated, give Tier 1 the existing branch and reproducer.

If the next step requires integration, another active session, hardware, consent or a human decision, identify the blocker and smallest useful action. Switching models cannot satisfy those conditions. If the approved scope is exhausted, verify the acceptance record and report completion or missing evidence. Never start another sprint by inference.
