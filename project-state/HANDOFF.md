# Handoff • Sprint 2 authorized

The workspace began empty. A private recoverable repository was created after verifying the owner. The [index](../README.md) explains every artifact. The [decision record](../docs/decisions/README.md) captures why the proposed product starts with one local job. Treat the target as a hypothesis until real user and hardware evidence exists.

Use [the reusable prompt and session procedure](../SESSION.md). The agent detects the active executor, looks up unfamiliar capabilities and asks for the exact model only when identity remains unclear. Use `python3 scripts/route.py --live` from clean current main after each handoff. Review [Oracle instructions](../OPENBOT.md) for remote work.

For OpenBot, use [the isolated setup](../OPENBOT.md). Canonical main and staging inbox have different histories. No automatic synchronization or merge. Only a verified, explicitly dispatched task may be claimed in staging. The trusted Mac handles [import and review](../docs/development/staging.md).

## Current checkpoint

[A01](tasks/A01.md) merged at `8cba3d761983c06768acb9270435d60b6d7aa810` after independent review on PR #1. Verified on private main. Planning checks passed 23 tests, clean Swift builds passed and all three smoke tests ran. No app behavior, permission or live hardware probe was tested.

[A03](tasks/A03.md) merged at `258b190dcd79094029a5c5a14a1b572fd1bc4a22` after fresh review on PR #3. All 14 threats have negative expectations across 34 cases. Four malformed copies were rejected. Planning, build and 3/3 smoke checks passed. Runtime denial tests remain open.

[A04](tasks/A04.md) merged at `89647ccb5ade8d8b314d424e434adc6878dd3382` after [independent review on PR #4](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/4#issuecomment-7762260673). Planning, build and all nine Swift tests passed. The additional section check accepted 65 legal sequences and rejected 3,841 invalid ones.

1. [A02](tasks/A02.md) merged at `63994fa2e69697efc795f688dea7f2cbfa4c46d2` after [round 4 approval](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/2#issuecomment-7764615362). Its handoff status line and round 3 notes are older than that review. [A05](tasks/A05.md) and [A06](tasks/A06.md) are also merged. TestSupport depends on Core since PR #7 (`18879617`).
2. [A09](tasks/A09.md) merged at `0eafb3e659a380ee9ff4b10330a021f1899d2fe9` ([PR #9](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/9)). Its handoff lists the Mac checks as pending, but they passed at integration. Staging has no dispatched card and `inbox` still holds the `3ba19ac` snapshot. Refresh it before any new dispatch.
3. [A10](tasks/A10.md) merged at `1afebebc9cd671b2c0257369a11de988ee16cdae` after [round 2 approval](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/8). Its handoff still says it awaits review. The renderer only replaces output in a folder holding its `.oncepath-fixtures` marker. Delete any older unmarked `results/fixtures` by hand once.
4. Under [D9](../docs/decisions/README.md), MVP input is user-selected image files only. Live capture is unsupported. See the [four runs](tasks/A07.md). See [known issues](KNOWN_ISSUES.md).
5. The founder waived the live A08 request and duration for Sprint 1 only. Apple Intelligence was off. A08 merged at `ca83ce590de5bcdb9dee7a25ac5debd365a25d5b` under D8. Generation remains unproven.
6. A07 merged at `ce01cb2d8dbf9a8c7d2c50c30b331f1f50e8209e` as unsupported. G01 merged at `784c905eebf250db0b24dfcf046dc0aa5594b261`. Sprint 1 is complete for files-only input. Sprint 2 authorizes B01–B13 and G02 in dependency order under D8 and D9.
7. The founder designated GPT-6.3 Astra on this Mac as sole integrator through MVP. Advance one sprint after each passed gate and record its scope before assignment. Human tests, permissions, spending, live services and publication still require separate approval. See [D8](../docs/decisions/README.md).
8. Use live routing after each integration. Hold B04 for approved disposable Keychain access. A separate review must cover each exact candidate before integration.

- B01 merged at `41a41d1acf39ee9810be2229d3d124edb10514a6`. Policy denies unsupported actions and requests review without issuing tickets.

- B03 merged at `8a24b6fe5a7aa434f0132c4e1479faf8a67edfff`. The private root opens and rechecks fixed local directories by descriptor.

- B02 merged at `927df18d9d4042a548318ff6a35dc561d7d3b486`. Stop closes the generation and cancels registered children outside the lock.

- B06 merged at `6fc8aeeb9582d7fc8867a978092f52fb6797497e`. The SQLite boundary is available to B12 for allowlisted audit records.

- B07 merged at `7c62930525a5b6ea5723fee2355296776f3cc878`. Approval binds the reviewed bytes and destination to separate staging and publication tickets with one 30-second deadline. All 100 additional concurrent double-click checks passed.

- B12 transferred from completed Gemini worker to GPT-6.3 Astra on task/b12-record-sanitized-outcomes at aa9a2f20901255ef52efafc0b6e01f2a0b3ccddc. Verify expiry survives duplicate writes and malformed reads, then obtain fresh independent review.
