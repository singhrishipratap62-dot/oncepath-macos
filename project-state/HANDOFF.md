# Handoff • Sprint 1 authorized

The workspace began empty. A private recoverable repository was created after verifying the owner. The [index](../README.md) explains every artifact. The [decision record](../docs/decisions/README.md) captures why the proposed product starts with one local job. Treat the target as a hypothesis until real user and hardware evidence exists.

Use [the reusable prompt and session procedure](../SESSION.md). The agent detects the active executor, looks up unfamiliar capabilities and asks for the exact model only when identity remains unclear. Use `python3 scripts/route.py --live` from clean current main after each handoff. Review [Oracle instructions](../OPENBOT.md) for remote work.

For OpenBot, use [the isolated setup](../OPENBOT.md). Canonical main and staging inbox have different histories. No automatic synchronization or merge. Only a verified, explicitly dispatched task may be claimed in staging. The trusted Mac handles [import and review](../docs/development/staging.md).

## Current checkpoint

[A01](tasks/A01.md) merged at `8cba3d761983c06768acb9270435d60b6d7aa810` after independent review on PR #1. Verified on private main. Planning checks passed 23 tests, clean Swift builds passed and all three smoke tests ran. No app behavior, permission or live hardware probe was tested.

[A03](tasks/A03.md) merged at `258b190dcd79094029a5c5a14a1b572fd1bc4a22` after fresh review on PR #3. All 14 threats have negative expectations across 34 cases. Four malformed copies were rejected. Planning, build and 3/3 smoke checks passed. Runtime denial tests remain open.

[A04](tasks/A04.md) merged at `89647ccb5ade8d8b314d424e434adc6878dd3382` after [independent review on PR #4](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/4#issuecomment-7762260673). Planning, build and all nine Swift tests passed. The additional section check accepted 65 legal sequences and rejected 3,841 invalid ones.

1. Tier 1 can reserve [A06](../planning/tasks/cards/A06.md) after a fresh live check. Keep grouping policy distinct from resolved grouping and keep ticket creation private. A09 waits for reviewed, recorded integration.
2. Tier 2 work remains with existing owners. The original Gemini 4 Hydrogen author should address the [A02 findings](KNOWN_ISSUES.md) on PR #2. A10 waits for A02 integration. The A05 reservation at `8b7bbd0` has no PR at this checkpoint. Verify ownership before resuming. New sessions need an explicit transfer to take either branch.
3. A07 and A08 still require A05 and their separate test approvals. Only Sprint 1 is authorized.
