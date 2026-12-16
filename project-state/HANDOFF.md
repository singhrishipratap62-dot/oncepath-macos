# Handoff • Sprint 1 authorized

The workspace began empty. A private recoverable repository was created after verifying the owner. The [index](../README.md) explains every artifact. The [decision record](../docs/decisions/README.md) captures why the proposed product starts with one local job. Treat the target as a hypothesis until real user and hardware evidence exists.

Use [the reusable prompt and session procedure](../SESSION.md). The agent detects the active executor, looks up unfamiliar capabilities and asks for the exact model only when identity remains unclear. Use `python3 scripts/route.py --live` from clean current main after each handoff. Review [Oracle instructions](../OPENBOT.md) for remote work.

For OpenBot, use [the isolated setup](../OPENBOT.md). Canonical main and staging inbox have different histories. No automatic synchronization or merge. Only a verified, explicitly dispatched task may be claimed in staging. The trusted Mac handles [import and review](../docs/development/staging.md).

## Current checkpoint

[A01](tasks/A01.md) merged at `8cba3d761983c06768acb9270435d60b6d7aa810` after independent review on PR #1. Verified on private main. Planning checks passed 23 tests, clean Swift builds passed and all three smoke tests ran. No app behavior, permission or live hardware probe was tested.

[A03](tasks/A03.md) merged at `258b190dcd79094029a5c5a14a1b572fd1bc4a22` after fresh review on PR #3. All 14 threats have negative expectations across 34 cases. Four malformed copies were rejected. Planning, build and 3/3 smoke checks passed. Runtime denial tests remain open.

[A04](tasks/A04.md) merged at `89647ccb5ade8d8b314d424e434adc6878dd3382` after [independent review on PR #4](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/4#issuecomment-7762260673). Planning, build and all nine Swift tests passed. The additional section check accepted 65 legal sequences and rejected 3,841 invalid ones.

1. [A02](tasks/A02.md) merged at `63994fa2e69697efc795f688dea7f2cbfa4c46d2` after [round 4 approval](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/2#issuecomment-7764615362). Its handoff status line and round 3 notes are older than that review. [A05](tasks/A05.md) and [A06](tasks/A06.md) are also merged. TestSupport depends on Core since PR #7 (`18879617`).
2. A09 belongs to OpenBot staging under D7. Head `36b666b` passed all 32 Swift tests on this Mac, but the integrator [requested changes](https://github.com/singhrishipratap62-dot/oncepath-openbot-staging/pull/1#issuecomment-7764477037) for a flaky temp-directory assertion and wrong recorded test counts. When a new head arrives, follow the import steps in [staging](../docs/development/staging.md), rerun the Mac checks, including repeated runs while another process writes to the temp directory, then integrate. Do not move `inbox` before then.
3. A10 is ready and unclaimed. A Tier 2 session on a Mac, in its own clone, can claim it with the ordinary procedure. It must read the A02 notes in [known issues](KNOWN_ISSUES.md).
4. A07 and A08 wait for the founder decisions recorded in the board. G01 needs the probe evidence. Only Sprint 1 is authorized.
5. The founder asked the integrator to stop when no major work is left and to resume only on request. Do not poll or look for filler work.
6. Continuity rule: workers push verified work in progress to their reserved branch after every step.
