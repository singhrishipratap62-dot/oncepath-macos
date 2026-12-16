# Handoff • Sprint 1 authorized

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
4. On 16 December 2026 the founder approved both probes. A07 may run on the primary Mac, replacing the disposable Mac requirement, with the founder operating the picker and only synthetic windows. A08 may send one synthetic request to the built-in Apple model, offline, with no download. The integrator session authors both, so a separate agent must review each before merge. The founder may pause at any point. A07 had four complete founder runs and is blocked. A08 found Apple Intelligence turned off, the founder chose to record the model as unavailable, and the reviewer put PR #10 on hold because the live request never ran. See [known issues](KNOWN_ISSUES.md). G01 needs recorded founder decisions first. One covers live window scope, files only or a reviewed capture change. The other covers whether A08's live request is waived. Neither may be inferred. Only Sprint 1 is authorized.
5. The founder asked the integrator to stop when no major work is left and to resume only on request. Do not poll or look for filler work.
6. Continuity rule: workers push verified work in progress to their reserved branch after every step.
