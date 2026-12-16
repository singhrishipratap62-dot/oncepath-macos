# Completed checkpoints

Sprint 1 integrations follow the planning history below. Release and live benchmarks remain open. See `git log --graph --oneline --all` and the annotated private planning milestone for the complete chain.

| Revision | Evidence |
|---|---|
| 39db325 | Initialized empty workspace, ignored sensitive/runtime outputs, verified owner and private origin. |
| 3bd189e | Integrated three independently researched reports from separate private branches. |
| 079aa0f | Recorded platform evidence, official subscription path, tool baseline and validated disposable Swift Testing setup. |
| a230246 | Proposed architecture and five decisions. |
| 23049a6 | Integrated threat model, benchmark manifest and launch/recovery plans. |
| 6a49331 | Specified product requirements, UX and privacy scopes. |
| f2d92e0, 99d05cb | Added extension, provider and MVP task seeds and resolved review issues. |
| 1802713, 42c3141 | Compiled the registry, cards and graph, then corrected fixture order and test discovery. |
| 599d649 | Generated and checked three schedules and rejected stale cards. |
| ac743bd | Integrated the operating guide, board, quality checks and private manual CI. |
| blueprint-v1 | Final planning controls, recovery, navigation, maintenance and verification. Resolve with `git rev-parse blueprint-v1^{}`. |

## Sprint authorization and session setup

- dce0bd9 recorded approval of Sprint 1 only, with all 11 cards unassigned.
- 6e677e7 added read-only model routing and tests for tier handoffs, gating, conflicts and scope exhaustion. These are planning changes. No implementation card was claimed.

- 35706df added current-executor identification and capability-based allocation across providers.
- 6bde1f0 integrated client entry points and independent PR review guidance.
- 5679103 added platform filters, live branch reservations and review preflight. Local disposable Git tests exercised competing clones and out-of-scope rejection. No real product task was claimed.

- f311f01 added the private staging isolation checks, tested separate snapshot history and kept the worker queue unassigned. Actions were disabled on the new staging repository. Oracle credential verification is still outstanding.

Future completions require the task ID, merged SHA, actual checks and the corresponding handoff. A row in this log is never a substitute for a tested checkout.

## Sprint 1

- [A01](tasks/A01.md) • [PR #1](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/1) merged and verified at `8cba3d761983c06768acb9270435d60b6d7aa810`. Independent approval for base `d11dca25c50a08790c0cfe184dc816160ab937f3` and head equal to candidate. On macOS 26.4 arm64 with Python 3.15.2 and Swift 6.3, isolated `make check` passed 23 tests, clean `swift build` and product-only rebuild passed, and `scripts/swift-test.sh` discovered and passed 3/3 smoke tests. Core has no dependencies. The executable build excludes TestSupport. Earlier sandbox failures remain in the handoff.
- [A02](tasks/A02.md) • [PR #2](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/2) merged and verified at `63994fa2e69697efc795f688dea7f2cbfa4c46d2`. Authored by Gemini 4 Hydrogen, with fixes by Codex and Claude Sonnet 5.5. The [fourth independent review](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/2#issuecomment-7764615362) approved head `57dc6ef0773c0d4f39da32d51983899d30190b98` on base `6b6027addeb806a084aecf0d52ed912b7b99d07a`. On macOS 26.4 arm64, `make check` passed 46 tests, A02 tests passed 23/23 on Python 3.15.2 and 3.9.6, and 8,387 fuzz runs per version found no defect. The integrator reran `make check`, the A02 tests, the validator and 14 Swift tests on the merged commit.
- [A03](tasks/A03.md) • [PR #3](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/3) verified on main at `258b190dcd79094029a5c5a14a1b572fd1bc4a22`. [Independent review](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/3#issuecomment-7762030751) covered base `797fb13f5b335a14c2a65a93b86d05dc668c31de` and head `4c49b2942614c54a6f8b92329359dbd6cb944a7f`. On the same isolated Mac configuration, 23 planning tests, Swift build and all three smoke tests passed. Matched 34 cases to 14 threats and 32 later test cards. Rejected all four malformed copies.
- [A04](tasks/A04.md) • [PR #4](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/4) merged and verified at `89647ccb5ade8d8b314d424e434adc6878dd3382`. [Independent review](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/4#issuecomment-7762260673) tested that exact head as a fast-forward of `a51c249d65d941a688378c41e8f4cc1cd85b101e`. On macOS 26.4 arm64, Python 3.15.2 and Swift 6.3, `make check` passed 23 tests. After a nested sandbox denial, the isolated host retry passed `swift build` and `scripts/swift-test.sh` (6 A04 tests and 3 smoke tests). After correcting actor isolation in a disposable reviewer check, all 3,906 section sequences through length five matched expectations. No live permissions tested. The first push failed locally on a malformed refspec. Rechecked both refs and verified the literal SHA on private main after retry.
- [A05](tasks/A05.md) • [PR #6](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/6) merged and verified at `49d86b327371c07767a4a6f782983c73fce62573`. Codex authored the work. Its worker stopped before pushing, so the integrator delivered head `0853082ab0efc87632723fded35c45cedc201d60` unchanged as a recorded transfer. An [independent Claude Sonnet review](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/6#issuecomment-7763282424) approved candidate `1f82978` on base `d93c07b`, and the integrated tree is identical. On macOS 26.4 arm64, Swift 6.3 and Python 3.15.2, these passed: `make check` (23 tests), `swift build`, `scripts/swift-test.sh` and `make test` (9 tests), `make app` twice, plist lint and comparison, arm64 with minimum macOS 26.0, and strict ad hoc codesign as `com.oncepath.local`. The integrator re-ran `make check`, swift-test, `make app` and codesign on main. The app was not launched and no permissions were tested.
- [A06](tasks/A06.md) • [PR #5](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/5) merged and verified at `92b40128da20424ada82a8c3123af27256524cbc`. Authored by Codex GPT-6.3 Astra. An [independent Claude Opus review](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/5#issuecomment-7763349536) approved head `952a898b6a2b1bc28ebb21c3fce61ada54e8ba5f` on base `d93c07b`. The integrator retested the combination with base `0e15f3b`. On macOS 26.4 arm64 with Swift 6.3, these passed: `make check`, 14/14 Swift tests, the strict concurrency build with warnings as errors, `make app` and strict codesign. External probes confirmed tickets and drafts cannot be built or encoded outside Core. Low follow-ups are listed in KNOWN_ISSUES.
- [A09](tasks/A09.md) • [PR #9](https://github.com/singhrishipratap62-dot/oncepath-macos/pull/9) merged and verified at `0eafb3e659a380ee9ff4b10330a021f1899d2fe9`. Authored by the OpenBot staging worker (Claude Sonnet 5.5) under D7. Imported from staging PR #1 head `b408a68f8cb79f2bc718286f2df9404cb2d08532` onto base `ffa682625246a113914a4c6a32942509be01cd47` with identical files. Independently reviewed by the Claude Opus 5.5 integrator after one round of changes. On macOS 26.4 arm64 with Swift 6.3, `make check` passed 46 tests, `swift build` passed, `scripts/swift-test.sh` passed 32 tests, also with strict concurrency and warnings as errors, and 40 of 40 repeats passed while the temp directory was being written to.
