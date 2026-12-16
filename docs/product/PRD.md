# Oncepath • product requirements

Draft 1, 16 December 2026. Owner is the founder. The founder approved the product direction and authorized Sprint 1 only. Start with technical Mac users who repeat the same project review at least weekly. Eventual vision is a personal desktop assistant that learns how work gets done, lets users inspect and change that knowledge and can act within explicit boundaries.

## The job to win

“When my weekly review ends, turn the decisions, actions and blockers scattered across screenshots into a handoff I can check. Next week let me reuse the structure without carrying over this week's private facts.”

A solo developer wants a compact list before closing windows. A project lead needs source context to verify what was actually agreed. A privacy-conscious Mac power user wants to see which inputs were kept and remove project settings. People seeking unattended messaging, broad browser automation, regulated decisions, unlimited screen observation or multilingual dictation are outside the pilot.

### Hypotheses to falsify

- A second use with fresh data should take less active work than copying by hand or editing a Shortcut. Compare the same end state, including corrections. If users must retype the procedure or correct more lines than they save, stop expanding the tool set.
- Five consenting pilot users try both paths in counterbalanced order. Seek three independent return users within seven days, at least four who can explain which information persisted and zero surprise writes. Report counts, failure reasons and time distributions. A small pilot informs prioritization, never a population claim.
- A successful first run alone does not validate learning. Watch the user inspect the stored slots, correct a grouping and handle a changed layout on run two. Use the [qualification protocol](../benchmarks/protocol.md) for engineering gates and [launch playbook](../business/launch.md) for external tests after approval.

## P0 release contract

| ID | Requirement | Observable completion |
|---|---|---|
| R01 | Local first launch with concise data policy, no account, keyboard entry and controls | Cold start shows model availability and Rules. No permission prompt until the matching action. Unsupported English mode explained. |
| R02 | Choose 1–6 local PNG/JPEG files or one current TextEdit/Preview window | One user gesture per selection. Single still indicator. Denial, unsupported window or stale selection yields no fallback capture. |
| R03 | Ask in English for actions, decisions, blockers, questions or all text | Local model maps request to ordered selectors. Explicit controls correct the result. Unsupported instructions cause no effects. |
| R04 | Show source-bound evidence, including omissions | A selectable row highlights its original box. User can change class, order and inclusion. Missing facts are never generated. |
| R05 | Teach Me guides a review. Do It prepares a new plaintext handoff. Automate is a supervised saved replay | Teach cannot write or reveal. Both effectful paths show an exact preview and ask every time. No unattended mode in beta. |
| R06 | Cancel at any stage and resume via a new run | Stop and Escape prevent future dispatch. An already published file is reported honestly. Corrections invalidate consent. |
| R07 | Create one new private file after approval | Unique fixed-root name and digest readback. Separate user-requested Finder reveal. No overwrite, append, send or purchase. |
| R08 | Save Workflow from verified execution | Review learned slots, name, category, grouping and expected effect. No literal source data. Verified replay status resets after editing. |
| R09 | Personal library plus Handoff and Open Questions | Reopen, rename, edit, categorize, delete and apply to new inputs. Show changed parameters and version. No external recipe loading. |
| R10 | Project memory is opt-in | Choose project explicitly. Inspect, change or forget grouping. Export approved preferences as a newly reviewed plain text document containing JSON, using the same private writer. No grants, keys or evidence. |
| R11 | Optional repetition suggestions | Explain three matching successes in the same project within seven UTC days. Dismiss for 14 days. Off clears observations. No activity outside own runs. |
| R12 | History, permissions and providers | Inspect or clear seven days of redacted outcomes. Disable live input or writes, view active scope and change local mode. No past raw chat. |
| R13 | Compact floating panel plus expandable library | Any error has a recovery action. Keyboard focus, VoiceOver, large text and reduced motion checks pass. |
| R14 | Rebuild and trust | Pass signed-local source install, no-network, threat, benchmark and recovery gates. Default scopes denied, revocable, limited to current task. |

## Journeys and edge conditions

1. **First handoff.** Choose a project or stay in a temporary session. Add screenshots. Request decisions and actions. Review missing and proposed lines against the images, change grouping, approve the exact output, inspect the result and decide independently whether to remember grouping and save the workflow. Abandoning a draft clears evidence.
2. **Next week.** Choose a saved procedure in Automate. Replace inputs with a reordered still. Inspect the project setting and fresh lines. If two proposed lines conflict, select or omit explicitly. Confirm the new document. A previous approval never carries over.
3. **Teach and recover.** Pick a window in Teach Me. Follow numbered source highlights and an explanation of the manual steps. Deny the picker, then choose a file. Switch to Do It only via a new request. A mid-run Stop cannot convert a draft into a verified result.
4. **Learn less.** Disable observation and forget project preferences. Rerun with defaults. Deleting history leaves exported documents intact. Deleting recipes removes all their revisions. Locked Keychain preserves the existing store.

## Nonfunctional and launch boundaries

Support English, single-column legible project notes, public macOS APIs and Apple Silicon macOS 26+. No standing screen grant required for files. Bound CPU, memory, input and time. Track delay from confirmed input to evidence separately from human approval and verified output. Proposed gates include 27/30 first runs, 29/30 saves, 57/60 replay slots, 27/30 layout changes, 40/40 preference lookups and no unauthorized effects. Require deterministic failure under permission loss. [Benchmark protocol](../benchmarks/protocol.md) governs denominators, sample conditions and all resource gates. [Threat model](../security/threat-model.md) governs negative tests.

## Roadmap

| Class | Scope | Entry and exit |
|---|---|---|
| P0 MVP | R01–R14, no paid service | Founder approval → working private file demo → changed-window rehearsal → measured source candidate. Release approval is separate. |
| P1 optional, outside launch estimates | Inert workflow export/import and Community labeling, local push-to-talk and an eligible ChatGPT plan adapter | Only after P0. Each feature needs an individual dependency, terms, performance, cancellation and consent gate. |
| P2 post-MVP | AX Teach overlays then bounded app actions, demonstration learning, scoped corrections, opt-in conversation search, schedules, additional providers, reviewed scripts and MCP | Choose by observed repeated work. Expand one supported app at a time with negative tests and reevaluate public APIs on OS changes. |
| P3 discovery | Windows, MLX optimization, isolated extensions, shared catalog and optional managed services | Feasibility tasks only until product demand, authority, costs, legal constraints and a new design are known. No marketplace, sync or paid infrastructure in this plan. |

A general desktop assistant remains the destination. This launch tests a much narrower claim. If the founder wants live mouse and keyboard control or mandatory subscription support at first release, reopen D1, budget separate safety and terms work and re-estimate before starting.
