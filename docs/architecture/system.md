# System architecture

This document defines the proposed MVP. No live processes exist in this repository. Use the [contracts](contracts.md), [learning rules](learning.md) and [provider boundaries](providers.md) alongside it.

## Runtime and ownership

One locally built macOS app. Root Swift package with library targets `Core`, `MacPorts`, executable `Oncepath` and matching tests. `Core` imports only portable Foundation and Swift primitives. No native object or persistent handle crosses into its state machine. `MacPorts` implements protocols, owns OS handles and cryptographic services. The composition root injects dependencies at launch. `Oncepath` views emit commands and display state, without calling tools or constructing authorization tokens. No network transport in P0.

~~~mermaid
flowchart LR
  U[Person] --> UI[Panel and Library]
  UI -->|commands| R[Run coordinator]
  R --> P[Policy and permits]
  R --> I[Input broker]
  I -->|selected stills| V[Vision OCR]
  V -->|line IDs and boxes| R
  R -->|bounded untrusted text| M[Local intent and line proposals]
  M -->|enums and IDs| R
  R -->|validated draft| UI
  UI -->|exact preview approval| P
  P -->|single effect| W[Exclusive writer]
  W -->|read back| R
  R -->|verified event| L[Trace compiler]
  L -->|save review| UI
  R --> S[Local metadata store]
  S --> K[Keychain]
  S -->|optional context| R
~~~

## Successful run

~~~mermaid
sequenceDiagram
  actor User
  participant UI
  participant Core
  participant Mac
  participant Store
  User->>UI: Select project and task
  UI->>Core: Begin with fresh generation
  Core->>Store: Read approved preference snapshot
  User->>Mac: Pick images or one live window
  Mac-->>Core: Short lived evidence identities
  Core->>Mac: OCR then propose missing labels locally
  Mac-->>Core: Candidates and boxes
  Core-->>UI: Review with omissions and uncertainty
  User->>UI: Correct order and confirm evidence
  Core-->>UI: Show exact text and new file target
  User->>Core: Approve this revision once
  Core->>Mac: Consume permit and publish exclusively
  Mac-->>Core: Readback digest and file identity
  Core->>Store: Record redacted result
  Core-->>UI: Verified and eligible to save
  User->>Core: Save Workflow and choose remembered settings
  Core->>Store: Commit version and separate allowed settings
~~~

## Capturing and interpreting the screen

1. Typed English instruction up to 400 characters. Trim, reject control codes and display literal text. Only the typed instruction and explicit controls can choose the task. Refuse outside-scope effects. A saved workflow skips intent planning. Define input selection before retrieval of evidence.
2. Default file picker via NSOpenPanel for 1–6 local regular PNG or JPEG stills, 12 MiB and 12 megapixels each, no arbitrary folder traversal. Open the exact file descriptor without following links, inspect metadata before decode, reject multi-frame, misleading type, over-limit or non-local placeholders. Reject aliases. Read downsampled oriented pixels serially, longest side 2,560 px. Never execute metadata or create recent-file entries. No implicit clipboard.
3. For a live input, explain scope first and light the indicator before requesting a picker. Only explicitly selected TextEdit or Preview via single-window system selection. Confirm the selected owning process and system app identity against that session's grant. Reject if identity, filter cardinality or readiness cannot be established. Acquire one image with SCScreenshotManager, no cursor, stream, audio or unattended retry. Drop filters and end indicator on every terminal path. Show a still preview before interpretation. API and TCC behavior across builds are first-week feasibility tests. If they fail, keep files demo-only until scope is reviewed.
4. Vision accurate English recognition in oriented pixel space. Attach stable per-run IDs by source then reading order (top row then left, row tolerance half median box height), never by guessed location. Convert normalized bottom-left boxes to top-left using `x*w, (1-y-height)*h, width*w, height*h` then aspect-fit with letterbox offsets. Reject nonfinite/out-of-frame values. Highlight the candidate in the captured image only. A changed layout causes fresh OCR, never interaction with old pixels.
5. Exact case-insensitive single-line prefixes `Decision:`, `Action:`, `Blocker:`, `Question:` give deterministic candidates. Require nonempty remainder. Blank/low-confidence inputs, unsupported multi-column ambiguity, duplicate conflicting labels or two plausible assignments require inspection. Default uncertainty threshold 0.85 for OCR, tune only on development fixtures. A confidence value is advisory. Unmapped nonempty lines remain visible. Invoke local proposal for novel lines only after showing the optional inference control. No inference on screens excluded by the user. Limit to 120 lines total, 240 characters each. Stop for smaller input instead of truncating silently.
6. A user can reclassify, include or omit exact lines. No synthesized facts. Before approval resolve every missing required section with a replacement, explicit skip for this run, or cancel. Cite each included line as `[S2 L3]`, with a clickable highlight in the review only. Export plain text, no URLs activated, markup execution or embedded pixels. Evidence links do not survive in memory after the run. Human verification covers OCR mistakes. Disk verification covers the approved bytes only.

## Concurrency and recovery

One exclusive active run. A coordinator actor owns lifecycle. MainActor renders a bounded state projection. Run ID and monotonic generation travel with every asynchronous completion. Serial capture and OCR, a single model request and a dedicated storage actor prevent memory spikes. Revalidate after every await. Use monotonic deadlines per capture after selection (5 s), OCR per image (8 s) and model batch (15 s). User review may wait 5 minutes idle before sensitive buffers are purged. Picker cancel yields no authority. Approval expires after 30 s, is single use and dies on edits, sleep, lock, permission change or generation mismatch.

A small synchronous lock-protected gate shared with Stop linearizes token validation, consumption and irrevocable admission of one publication. No awaits, model work, database IO or large writes under that lock. Journal both random basenames before opening an exclusive private stage. Persist the verified descriptor identity before staging approved bytes. Verify and fsync before publication. Bound a staged effect to its digest and output directory handle. Synchronously admit a single call inside the gate. Release the lock before exclusive same-directory rename (`renameatx_np`, `RENAME_EXCL`). No extra work or queue hop between admission and the call. A previously admitted operation may finish after Stop. Report it. Read back from the final safe descriptor, verify identity, byte count and digest. Finder reveal requires a fresh explicit action and recheck. Report only that Finder was asked. Never advance from a dispatch result alone.

Escape in either active surface, always-visible Stop and menu Stop close the gate before queuing asynchronous teardown. Clear pending grants, invalidate generation, cancel child tasks and discard late callbacks. Pending tasks may finish computing. No new effects after the stop boundary. Foreground control in later releases also requires an independent system-wide stop path and physical takeover. Sleep or session lock cancels. Focus change pauses any future input action. P0 permits switching to the system picker.

| Failure | State and resolution |
|---|---|
| Permission denied, revoked, hidden or stale window | Release frame, show exact missing grant and explicit file alternative. No permission loops. |
| Model cold, unavailable or invalid | Explain reason, user may choose deterministic fields. No silent provider fallback. |
| Empty or conflicting OCR | Block export until explicit resolution or new evidence. No generic click retry. |
| Storage unavailable or disk full before commit | Do not publish. Remove only owned staging files on safe cleanup. Retry with new approval. |
| Crash, timeout or Stop during publish | Private journal tracks opaque run, stage and target IDs plus verified object identity. Reconcile only our staging root on next launch. Mark unknown if presence or digest cannot be proved. Show possible effect. Never auto-replay. |
| Final verification or journal write fails | Surface partial outcome with inspect action. Never overwrite, relabel as successful or offer learning. |
| Bad migration or Keychain failure | Keep store closed. Offer session-only mode without persistent learning or new effects needing the journal, plus recovery. No silent reset. |

## Future computer control

Route native scoped APIs first, then approved app integrations, then public AX element actions with role, identifier, PID, window and fresh readback. Scripts, shell and MCP are separate risk classes requiring signed reviewed operations, explicit scope, constrained environment, bounded time, no free-form remote commands and revocable tool-level grants. Last resort visual input needs calibrated monitor, scale, focus and target verification immediately before dispatch. Reobserve after each effect. Missing proof pauses. Never escalate a blocked action via another route.

Background means headless native operations only, with expiring per-workflow grants, status menu, awake/unlocked preconditions and no stolen foreground. Timed runs need explicit schedule, timezone and missed-run policy. No surprise catch-up after sleep. Future Windows uses separate UI and providers mapping the same DTOs to UI Automation, Windows capture APIs, credentials and local file semantics. Share conformance fixtures before deciding whether to port Swift or reimplement the small reducer. No Windows parity claim.
