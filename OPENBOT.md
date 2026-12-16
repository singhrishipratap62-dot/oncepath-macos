# OpenBot and OpenBoard on Oracle

**Default role — private pull request worker.** These instructions apply to a coding agent hosted on Oracle, regardless of the specific OpenBot, OpenBoard, Hermes or other runtime. [OpenBot](https://github.com/openbot-hub/openbot/blob/main/docs/architecture/agents.md) and [OpenBoard](https://github.com/OpenBoardLabs/openboard) are distinct projects. No installation or server connection is assumed.

## One-time founder setup

1. Give the agent an isolated non-admin account and a separate workspace per simultaneous worker. Use Git, Python 3.9+, make and an approved GitHub client. Keep private source and credentials away from unrelated users and jobs. Only use a coding service already authorized to see this private repository. No paid agent or inference service is enabled here.
2. Verify which GitHub account and exact repository the agent may use. **Main is currently unprotected.** A credential with repository contents write can potentially bypass branch instructions. For an untrusted host keep canonical access read-only and use a trusted branch-limited broker or an independently approved private staging repository for proposed changes. For direct private PRs, use protected main where available, with a dedicated restricted identity, or accept the procedural risk only for trusted workers. Review [GitHub access limits](docs/development/review.md). Never give the agent the founder's credentials, an unrestricted key or server administrator access.
3. Attach `singhrishipratap62-dot/oncepath-macos` privately. Set the repository root as the agent's workspace. Set the [unchanged session prompt](SESSION.md) as its recurring instruction if it supports saved instructions. If the client cannot discover repository files automatically, give it the same prompt at session start. Never store tokens in the prompt, Git URLs or tracked files. Do not enable automatic merge or automatic deployment.
4. Test read access first. Confirm the remote, private visibility, authenticated identity, branch list, open PRs and latest main. Run `make check` and the read-only live selector. Do not reserve a card merely to test configuration. No polling service is needed.

## Each time you work from the phone

A mobile message can start or resume the configured agent. The server's actual coding executor determines the tier. The laptop may stay offline during portable work. Follow [AGENTS.md](AGENTS.md) and [SESSION.md](SESSION.md) on current trusted main, including the project state, current card and security requirements.

| First-sprint work | What a Linux worker can do |
|---|---|
| A02 · Tier 2 | Validate synthetic benchmark case definitions with Python and tests. |
| A03 · Tier 1 | Define the denial matrix from the threat model and prove structural coverage. |
| A01, A04–A10 and G01 | Require Apple Silicon and the Mac toolchain for full acceptance. Offer a read-only design review or review a portable PR if qualified. Never claim Apple permissions, model availability or GUI tests from the server. |

For every change, verify the live branch reservation before any edit. Use the exact card branch, run portable checks on synthetic data, keep a handoff on that branch and open a private PR. A hold must name the missing test or permission and next owner. Do not push main, edit the board, merge, invite people, publish, buy anything or run an unfamiliar PR on the Oracle host. Leave active work discoverable on GitHub when the mobile session ends.

With read-only canonical access, request a preassigned reservation through the trusted integrator or approved broker. Use only its explicitly designated private staging branch. The integrator verifies the binding and imports the reviewed proposal into the canonical task branch and PR. The normal self-claim helper intentionally accepts only the canonical origin. Never substitute a public fork, unapproved mirror, or new credential. If no write path exists, report that limitation and preserve the local work safely.

## Return to the Mac

The trusted integrator fetches fresh main and open PRs, checks the [review procedure](docs/development/review.md), runs any required Mac tests on an isolated candidate and integrates accepted changes serially. Record actual merge and test evidence on main. A PR requiring changes goes back to its author on the same branch. Another worker can take over only after an explicit transfer. Report task ID, branch, remote head, PR, test results, outstanding checks and next safe action. No second copy of the entire board is maintained on Oracle.
