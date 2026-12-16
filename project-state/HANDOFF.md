# Handoff • Sprint 1 authorized

The workspace began empty. A private recoverable repository was created after verifying the owner. The [index](../README.md) explains every artifact. The [decision record](../docs/decisions/README.md) captures why the proposed product starts with one local job. Treat the target as a hypothesis until real user and hardware evidence exists.

Use [the reusable prompt and session procedure](../SESSION.md). The agent detects the active executor, looks up unfamiliar capabilities and asks for the exact model only when identity remains unclear. Use `python3 scripts/route.py --live` from clean current main after each handoff. Review [Oracle instructions](../OPENBOT.md) for remote work.

For OpenBot, use [the isolated setup](../OPENBOT.md). Canonical main and staging inbox have different histories. No automatic synchronization or merge. Only a verified, explicitly dispatched task may be claimed in staging. The trusted Mac handles [import and review](../docs/development/staging.md).

## Current checkpoint

[A01](tasks/A01.md) merged at `8cba3d761983c06768acb9270435d60b6d7aa810` after independent review on PR #1. Verified on private main. Planning checks passed 23 tests, clean Swift builds passed and all three smoke tests ran. No app behavior, permission or live hardware probe was tested.

[A03](tasks/A03.md) merged at `258b190dcd79094029a5c5a14a1b572fd1bc4a22` after fresh review on PR #3. All 14 threats have negative expectations across 34 cases. Four malformed copies were rejected. Planning, build and 3/3 smoke checks passed. Runtime denial tests remain open.

[A04](tasks/A04.md) merged at `89647ccb5ade8d8b314d424e434adc6878dd3382` after [independent review on PR #4](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/4#issuecomment-7762260673). Planning, build and all nine Swift tests passed. The additional section check accepted 65 legal sequences and rejected 3,841 invalid ones.

1. Tier 1 can reserve [A06](../planning/tasks/cards/A06.md) after a fresh live check. Keep grouping policy distinct from resolved grouping and keep ticket creation private. A09 waits for reviewed, recorded integration.
2. The founder stopped all earlier workers and appointed Claude Opus 5.5 as integrator. The integrator transferred A02 and delivered Codex's fix at `12e8f63`. A fresh independent review [requested changes](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/2#issuecomment-7763254337) for silently accepted duplicate JSON keys and a RecursionError traceback on deep nesting. The next owner is whoever the integrator labels in `active`. A10 waits for A02 integration.
3. [A05](tasks/A05.md) merged at `49d86b327371c07767a4a6f782983c73fce62573` after [independent review](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/6#issuecomment-7763282424). A07 and A08 are dependency-ready but still need their separate founder test approvals. Only Sprint 1 is authorized.
4. [A06](tasks/A06.md) merged at `92b40128da20424ada82a8c3123af27256524cbc`. TestSupport depends on Core since reviewed [PR #7](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/7) (`18879617`), so A09 is dependency-ready. A07 and A08 are blocked on founder decisions recorded in the board.
5. OpenBot staging (Claude Sonnet 5.5) holds A09 under D7. When the laptop returns, run the staging.md import procedure on its PR. A10 can go to staging after A02 integrates. A08 can run on this Mac; the founder accepts it and reports Apple Intelligence turned off, so an unavailable result is expected.
6. Session paused by the founder. A02 head `57dc6ef` has round-4 fixes for fresh_tokens growth limits and escaped ids, but has no completed review. Next session: start a fresh independent review of PR #2, reusing the fuzz cases listed in its review comments. Merge if approved, then dispatch A10 to staging.
7. Continuity rule: workers push verified work-in-progress to their reserved branch after every step. The A02 and A05 results previously survived only in local clones.
