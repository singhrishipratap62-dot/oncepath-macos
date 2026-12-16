# Development and integration

## Branch discipline

These commands apply to the canonical checkout. The [separate staging procedure](staging.md) reserves portable cards for the Oracle worker. Use [OPENBOT.md](../../OPENBOT.md) on the server.

Use the private repository `singhrishipratap62-dot/oncepath-macos`. One operator integrates a single reviewed change at a time. Planning uses controlled checkpoints on main plus isolated branches. Each product card requires a private PR and [independent feasibility review](review.md). Product tasks always use a named branch. Separate local clones under ignored `.work/` or Git worktrees under the environment's approved worktree location can isolate simultaneous edits. Commit all durable material to project paths and the verified private remote. Never rely on an auxiliary checkout for recovery. Avoid assigning two people the same tester, signer, project file, machine permissions or UI session even when source files differ.

~~~sh
git status --short --branch
gh api user --jq .login
gh repo view singhrishipratap62-dot/oncepath-macos --json visibility,owner,url
git remote get-url origin
git fetch origin --tags
git branch --remotes
gh pr list --state open
make check
python3 scripts/route.py --live
~~~

### Reserve a branch across machines

Use the [session procedure](../../SESSION.md) and [model guide](../../planning/model-allocation/README.md). Run selection against clean, verified main. The helper's live mode consults GitHub and overlays existing authorized task branches onto board assignments in memory. The board is authoritative for scope, the remote task branch for ordinary reservations, the PR for review, and merged main with the recorded SHA for completion. Multiple clients do not edit the same board during development.

1. Check owner identity, private origin, current head, active PRs, previous handoffs and exact files. Use one clone per simultaneous session. The approved sprint scope already exists on main. Compare the card with both platform and authority. The two-agent Balanced schedule is a forecast. More clients may run concurrently only on genuinely disjoint ready work or independent reviews.
2. For an ordinary unassigned card run `python3 scripts/claim.py ID` using the selected card ID and pass the same executor argument and any required evidence as the live selector. This writes an empty reservation commit to the **specified private task branch** and switches this checkout only after checking the winning SHA. No new product work may begin until verified. Ordinary claims use GitHub CLI user authentication. If an authorized client cannot run that helper, have the trusted integrator reserve the exact branch and record its owner before transferring it.
3. Two competing claims from the same base have unique sibling commits. A normal push permits only one to create the branch. If a push fails, re-fetch, inspect the branch, and do not edit until ownership is certain. If main moves or the network fails after a push, the reservation might already exist. Reconcile it explicitly. Never force, auto-delete, or infer that an old branch has expired. Keep WIP on the assigned branch. An empty claim alone records no completed work.
4. The trusted integrator serializes exclusive cards, gated tests and transfers, recording the authorized ID and a non-sensitive owner label and branch in `active` on main before assigning. Confirm that no conflicting claim, UI test or PR is open. When a worker has explicitly released a branch, name the new assignee, exact remote head and outstanding evidence in the handoff. Resume from this verified branch only. Preserve open PR history, retest and request fresh review. The helper intentionally declines to take over such work.
5. After reserving, recheck current main and authorization before effects. Record the claim commit in the task handoff. Include tested head and base in the PR. Keep one PR for that branch, post evidence via the PR template and leave incomplete work on hold. Never use a public fork or personal credentials on an untrusted worker.

### Deliver a private proposal

Set BRANCH from the assigned card. Inspect `git diff`. Stage only owned files. Inspect `git diff --cached` and `git diff --cached --check`. Commit using the recommended message, push with `git push -u origin "HEAD:refs/heads/$BRANCH"` and verify `git ls-remote origin "refs/heads/$BRANCH"` equals `git rev-parse HEAD`. Never include sensitive data even on a WIP branch. Before switching tools, push any safe checkpoint and write its handoff. If authentication fails use official `gh auth login --hostname github.com --web`. Do not request a token in chat.

For an integration checkpoint on trusted main after fetching, run `python3 scripts/review.py ID` and compare its hashes to the live PR. The preflight reads committed paths, history and ownership only. Check all files and approvals using [the review gate](review.md). Then fetch and compare `git diff --stat origin/main...origin/$BRANCH` to the card. Inspect all content and any dependency changes. Verify card evidence against a fresh candidate checkout. Merge to an integration branch based on current main, run combined tests and then fast-forward main from the verified candidate. If remote main advanced, repeat integration. Never skip a safety gate for an urgent fix. Revert with a reviewed revert commit and rerun affected gates. Preserve the predecessor and sanitized reproducer. Milestone tags point to tested revisions and must not be moved.

### Continuous maintenance

- Before each assignment, check board, prerequisites, current changes, gates, outstanding confirmations and budget. On handoff, record outcomes, actual token use when available, time, blocked evidence and next card. A blocked dependency stays blocked until verified.
- For shared contracts, agree on one version, implement fixtures and negative tests first, merge them before downstream consumers, then integrate in [schedule order](../../planning/sprints/README.md). Incompatible changes require a decision, version, migration, backward-compatibility tests and a coordinated merge. Do not silently update all cards mid-sprint.
- Daily while active, reconcile remote branch SHAs, open reviews, incomplete work, outstanding security issues and ownership. Weekly, run a clean clone, inspect dependencies and advisories, verify tags and backup recovery. Only prune fully merged branches with approval. Recheck provider terms, entitlements, current models and release toolchain before each release.
- [Protected branch availability](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches) depends on plan and visibility. No paid setting assumed. Use review checkpoints and no-force policy now. If existing plan supports it, propose required checks on main after CI has demonstrated reliability.

## CI and checks

Local `make check` is the $0 planning gate. It regenerates in memory, checks exact output, validates dependencies, scheduling and file ownership, runs planning tests and verifies local links and required state. [GitHub workflow](../../.github/workflows/check.yml) uses manual dispatch only on trusted main. No event on push, secrets, deployment, writable repository token or uploaded artifacts. The checkout pin was resolved from the official v7.0.1 commit on 16 December 2026. [Private Actions usage](https://docs.github.com/en/actions/concepts/billing-and-usage) is metered. Confirm remaining included usage and [stop-spending controls](https://docs.github.com/en/billing/how-tos/set-up-budgets) before dispatch. Otherwise use local checks only. Do not run untrusted PR code on a privileged personal runner.

After A01, run Swift build and discovered Swift Testing suites for Mac product changes. Portable changes must satisfy their own requirements. A05 adds bundle and strict codesign verification. Core tests use deterministic doubles and clocks. Integration checks use real SQLite with isolated roots and injected Keychain and permission status. Fakes cannot prove actual UI behavior. V04 and V05 rerun the security matrix. Only approved real desktop sessions can complete final acceptance. Record N, revision, environment, skipped steps and aggregate failures. Check [release gates](../release/distribution.md) before each milestone.

## Input and status format

PSV fields in order are ID, priority, tier, size, comma-separated predecessors, owned output path, objective, requirement, test oracle and external gate. Use a single hyphen for none and no literal pipe inside fields. The compiler adds tests, ownership, state output, branch, timings, costs, inputs and complete prompts. The dependency CSV and schedules are reproducible. Card IDs identify engineering work. Benchmark B and F case references in test instructions are separate from the similarly numbered task IDs. A renamed task requires removing its obsolete generated card after review.

The board's default is planned. The integrator sets `authorized` to IDs expressly in scope, `active` to an ID → assignee map, `blocked` to ID → reason, and `done` to ID → merged commit. Only active or explicitly authorized IDs may start. Remove finished IDs from authorized and active. A separate `project-state/tasks/ID.md` accompanies every active handoff and completion. `make next` is an offline projection. The live selector adds existing remote reservations. Only the trusted integrator writes the board. No generated file records a fabricated completion.
