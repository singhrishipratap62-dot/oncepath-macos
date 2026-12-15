# Development and integration

## Branch discipline

Use the private repository `singhrishipratap62-dot/oncepath-macos`. One operator integrates a single reviewed change at a time. Initial planning uses controlled checkpoints on main plus isolated research branches. Product tasks always use a named branch. Separate local clones under ignored `.work/` or Git worktrees under the environment's approved worktree location can isolate simultaneous edits. Commit all durable material to project paths and the verified private remote. Never rely on an auxiliary checkout for recovery. Avoid assigning two people the same tester, signer, project file, machine permissions or UI session even when source files differ.

~~~sh
git status --short --branch
gh api user --jq .login
gh repo view singhrishipratap62-dot/oncepath-macos --json visibility,owner,url
git remote get-url origin
git fetch origin --tags
git switch -c "$BRANCH" origin/main
make check
~~~

Set BRANCH from the assigned card. Inspect `git diff`. Stage only owned files. Inspect `git diff --cached` and `git diff --cached --check`. Commit using the recommended message, push with `git push -u origin HEAD` and verify `git ls-remote origin "refs/heads/$BRANCH"` equals `git rev-parse HEAD`. Never include sensitive data even on a WIP branch. Before switching tools, push any safe checkpoint and write its handoff. If authentication fails use official `gh auth login --hostname github.com --web`. Do not request a token in chat.

For an integration checkpoint, fetch and compare `git diff --stat origin/main...origin/$BRANCH` to the card. Inspect all content and any dependency changes. Verify card evidence against a fresh candidate checkout. Merge to an integration branch based on current main, run combined tests and then fast-forward main from the verified candidate. If remote main advanced, repeat integration. Never skip a safety gate for an urgent fix. Revert with a reviewed revert commit and rerun affected gates. Preserve the predecessor and sanitized reproducer. Milestone tags point to tested revisions and must not be moved.

### Continuous maintenance

- Before each assignment, check board, prerequisites, current changes, gates, outstanding confirmations and budget. On handoff, record outcomes, actual token use when available, time, blocked evidence and next card. A blocked dependency stays blocked until verified.
- For shared contracts, agree on one version, implement fixtures and negative tests first, merge them before downstream consumers, then integrate in [schedule order](../../planning/sprints/README.md). Incompatible changes require a decision, version, migration, backward-compatibility tests and a coordinated merge. Do not silently update all cards mid-sprint.
- Daily while active, reconcile remote branch SHAs, open reviews, incomplete work, outstanding security issues and ownership. Weekly, run a clean clone, inspect dependencies and advisories, verify tags and backup recovery. Only prune fully merged branches with approval. Recheck provider terms, entitlements, current models and release toolchain before each release.
- [Protected branch availability](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches) depends on plan and visibility. No paid setting assumed. Use review checkpoints and no-force policy now. If existing plan supports it, propose required checks on main after CI has demonstrated reliability.

## CI and checks

Local `make check` is the $0 planning gate. It regenerates in memory, checks exact output, validates dependencies, scheduling and file ownership, runs planning tests and verifies local links and required state. [GitHub workflow](../../.github/workflows/check.yml) uses manual dispatch only on trusted main. No event on push, secrets, deployment, writable repository token or uploaded artifacts. The checkout pin was resolved from the official v7.0.1 commit on 16 December 2026. [Private Actions usage](https://docs.github.com/en/actions/concepts/billing-and-usage) is metered. Confirm remaining included usage and [stop-spending controls](https://docs.github.com/en/billing/how-tos/set-up-budgets) before dispatch. Otherwise use local checks only. Do not run untrusted PR code on a privileged personal runner.

After A01, run Swift build and discovered Swift Testing suites for every product change. A05 adds bundle and strict codesign verification. Core tests use deterministic doubles and clocks. Integration checks use real SQLite with isolated roots and injected Keychain and permission status. Fakes cannot prove actual UI behavior. V04 and V05 rerun the security matrix. Only approved real desktop sessions can complete final acceptance. Record N, revision, environment, skipped steps and aggregate failures. Check [release gates](../release/distribution.md) before each milestone.

## Input and status format

PSV fields in order are ID, priority, tier, size, comma-separated predecessors, owned output path, objective, requirement, test oracle and external gate. Use a single hyphen for none and no literal pipe inside fields. The compiler adds tests, ownership, state output, branch, timings, costs, inputs and complete prompts. The dependency CSV and schedules are reproducible. Card IDs identify engineering work. Benchmark B and F case references in test instructions are separate from the similarly numbered task IDs. A renamed task requires removing its obsolete generated card after review.

The board's default is planned. The integrator sets `authorized` to IDs expressly in scope, `active` to an ID → assignee map, `blocked` to ID → reason, and `done` to ID → merged commit. Only active or explicitly authorized IDs may start. Remove finished IDs from authorized and active. A separate `project-state/tasks/ID.md` accompanies every active handoff and completion. `make next` reports eligibility, never assigns a task. No generated file records a fabricated completion.
