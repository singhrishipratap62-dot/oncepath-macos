# Sprint 2 • Safe effects

G01 merged at `784c905eebf250db0b24dfcf046dc0aa5594b261`. Sprint 1 is complete for files-only input. Sprint 2 authorizes B01–B13 and G02 in dependency order under D8 and D9.

See the board for active work and verified merges. Use synthetic fixtures. B04 remains blocked until separate disposable-account Keychain approval. B06 follows B03, B07 follows B01 and B02, and B12 follows B06. Follow the [board](board.json) and [task dependencies](../planning/tasks/README.md) for the remaining cards. G02 requires independent review of privileged paths.

The founder designated GPT-6.3 Astra on this Mac as sole integrator. Move to the next sprint only after the gate passes and its integration is verified. Human tests, spending, new permissions, live services and publication require separate approval. No window or model probes. See [G01](../docs/development/evidence/G01.md) and the [decisions](../docs/decisions/README.md).

- B01 merged at `41a41d1acf39ee9810be2229d3d124edb10514a6`. Policy denies unsupported actions and requests review without issuing tickets.

- B03 merged at `8a24b6fe5a7aa434f0132c4e1479faf8a67edfff`. The private root opens and rechecks fixed local directories by descriptor.

- B02 merged at `927df18d9d4042a548318ff6a35dc561d7d3b486`. Stop closes the generation and cancels registered children outside the lock.

- B06 merged at `6fc8aeeb9582d7fc8867a978092f52fb6797497e`. The SQLite boundary is available to B12 for allowlisted audit records.

- B07 merged at `7c62930525a5b6ea5723fee2355296776f3cc878`. Approval binds the reviewed bytes and destination to separate staging and publication tickets with one 30-second deadline. All 100 additional concurrent double-click checks passed.

- B12 merged at `8471f13e5b32a28d5fc30710574e03e996ef60c1`. The seven-day activity log stores allowlisted values only. Expiry commits before duplicate, malformed or invalid records report failure.
