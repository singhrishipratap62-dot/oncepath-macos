# Risk and technical debt register

All entries remain open unless marked resolved. P0 concerns block a claim of readiness until tested. Likelihood and impact are qualitative design judgments. The named integration gate owns retesting.

| Risk | Likelihood / impact | Trigger and mitigation | Owner |
|---|---|---|---|
| Unprotected private main | High impact / access dependent | Branch discipline cannot enforce isolation. Keep OpenBot credentials scoped to staging alone. Reject any credential that can read the original private project. Never allow direct production writes from the server. | Founder |
| Staging ref tampering | Medium / high | A staging writer may alter inbox. Pin the approved snapshot before code execution. Never auto-promote changes. | Integrator |
| Unresolved session model | Medium / medium | Check current-turn metadata. Ask only for an unresolved label. With insufficient evidence assign no work. | Integrator |
| Picker returns unverified scope or requires excessive grant | Medium / high | Confirm signed owner, singular filter, denial and revocation. Stop the live path on any uncertainty. Scope change needs founder approval. | G01 |
| Local model unavailable, misinterprets tasks or changes across OS | High / high | Check eligibility, English, offline model and rules separately. Freeze fixtures and requalify after OS changes. | G01, G03 |
| Ad hoc rebuild loses Keychain access or TCC continuity | High / high | Rehearse rebuild and key loss. Keep protected state closed and recover explicitly. | G02, V11 |
| Consent races or uncertain crash output | Medium / critical | Independent fence tests and journal reconciliation. Zero unapproved or duplicate writes. | G02, V05 |
| OCR misses numbers or reverses reading order | High / high | Show all omissions with evidence. Block ambiguous or unsupported layouts. Never claim verified facts. | G03 |
| Plaintext output disclosed by backup or indexing | Medium / high | Plaintext warning, private directory, no raw evidence in learned records. Same-user compromise remains outside guarantee. | G04 |
| Preference or count crosses projects | Medium / high | Exact scope, generation invalidation and restart tests. Never store unapproved data. | G05 |
| Founder quota, testing time or second machine unavailable | High / high | Measure early, use sequential plan, borrow authorized test hardware or narrow verified claims by decision. No spending assumption. | G06 |
| Saved extraction has weak repeat value | Medium / high | Manual baseline and return study. Interview users before expanding if retention or comprehension misses. | Founder |
| Plan auth terms or regional eligibility change | High / medium | No P0 dependency. Recheck current authority, never import unrelated tokens. | Q01 |
| Name clearance and release rights | Unknown / high | No trademark clearance or outside contributions assumed. Apache-2.0 was selected. Confirm ownership, rights and name before publication. | Founder |

## Sprint 1 integration

- **Live capture is unsupported.** On macOS build 25E246 `SCScreenshotManager` declined both windows unless the app had the general Screen Recording permission. Keeping the picker active did not help. Window identity, Finder refusal, cancel and closed window refusal worked. Under [D9](../docs/decisions/README.md), MVP input is user-selected image files only. Live capture is unsupported. A single frame from a picker-based stream is untested and the threat model forbids streams. Both probe entry points are retired. A previous OS permission entry may remain. See [A07](tasks/A07.md).
- **A08 is unverified.** Apple Intelligence is off on the test Mac, so no model request ran. Treat the AI path as unverified. The founder waived the live A08 request and duration for Sprint 1 only. Apple Intelligence was off. A08 merged at `ca83ce590de5bcdb9dee7a25ac5debd365a25d5b` under D8. Generation remains unproven. Three probe fixes are listed in its record and are needed before any live run.
- A01 established test discovery. The app shell is still a placeholder. A05 produces an ad hoc signed bundle that passes strict verification. A stale `build/.oncepath-bundle.lock` after SIGKILL needs manual removal. App launch and TCC continuity remain untested.
- A02 validates structure only. A10 now rejects line breaks, enforces canvas, pixel and row-fit limits, and ignores substitution key order. The validator does not enforce that all cases are present.
- A10 is fixed on main, but revision `f31b18a` in its history deletes `Sources/` when run with output `.` on a Mac. Never run that revision outside a disposable clone. A render interrupted while writing leaves a folder without a marker, which must be deleted by hand. Fixture digests depend on the macOS version, so regenerate them after an OS update.
- A09 doubles have no wait timeout, and several sleepers woken by one `advance` run in scheduler order. They cannot satisfy manual or hardware gates.
- A03 establishes denial expectations only. Runtime enforcement, including Stop ordering and stale approvals, remains unverified.
- A06 follow-ups:
  - `Core.Preview` clashes with SwiftUI `Preview`. Consider renaming it before G01 freezes the boundaries.
  - The payload-free `saveWorkflow` and `setPreference` effects require F02, F04 and F05 to bind the approved choices inside Core.
  - Swift's built-in debug printing still shows Ticket, Draft and Line fields, so adapters must never log them.
  - `Store.export` can only throw for some scopes.
- A04 validates value shapes only. A06 must keep ticket creation private. Consumers must independently check run freshness, project scope and revision before effects.

## Debt with retirement triggers

- TD1 • One unsandboxed process minimizes packaging work. Before accepting executable plugins or external tools, isolate code and contain egress (E39–E43).
- TD2 • The closed linear schema handles one extraction family. Revisit only when repeat users justify a new operator. Require migration and negative tests (E01).
- TD3 • Ad hoc source builds are less convenient and may lose permission continuity. Revisit after funding and a separate signing decision (E48).
- TD4 • Swift platform coupling leaves Windows unvalidated. Reuse conformance fixtures before committing to a port (E44).
- TD5 • Synthetic data cannot establish natural screenshot accuracy, accessibility across devices or retention. Seek consent for a separate pilot after qualification. Keep private material out of Git.

## Resolved in design

The review removed disk IO from the Stop lock, made staging journaled, separated 14-day mutes from seven-day counts, moved fixture generation before OCR, and placed sensitive tests under discoverable SwiftPM targets. Each still needs runtime evidence.

## A07 security review • 17 December 2026

An independent GPT-6.3 Astra session inspected A07 head `64e14440b594ef72c2f98569dddd1e60d0252d3b` against `d1bef2b89c2883d1f64069e6d99e558d1dedb0cb`. This was a static assessment. No capture was attempted. Keep window capture blocked. The only successful still followed a broad permission grant. Keeping the picker active did not resolve the denial. A one-frame stream still violates the [threat model](../docs/security/threat-model.md).

Before considering another test, address these findings in the branch's `Tests/spikes/PickerProbe.swift` and obtain independent review.

- Lines 80–91 record whether displays are absent but do not require it before granting access. Reject any display or ambiguous selection.
- Lines 375–390 allow a retry with the same filter after some errors. Consume the selection once. Require a fresh choice after failure.
- The post-capture identity check only reports its result. Discard the image before inspecting pixels if identity is stale or uncertain. A closed window can linger in the window list.

Any future test requires an approved design and separate founder-operated synthetic session with a verified clean permission baseline. Check Stop, lock, late callbacks, observer cleanup, absence of unrelated frames and data retention. The probe alone missed a permission change. No approval for a stream, standing permission, new live test or G01 follows from this assessment.

## Sprint 2

G01 froze the files-only interfaces. B01 must deny window effects even with an existing grant. Record omitted window benchmark cases B08–B10 separately without credit. AI remains unverified. Runtime Stop ordering and filesystem containment still require tests. B04 needs an approved disposable account and test Keychain access.

- B01 • The driver must supply current trusted state. Expiry and admission remain separate.

- B03 • Wrong owners were simulated. All extended ACLs are refused. A concurrent same-user rename between checks remains possible.

- B02 • One pending ticket and 32 registered children per fence. Admitted work may still finish and must be reconciled.

- B06 • Power-loss recovery, disk exhaustion and concurrent same-user renames remain untested. Treat postcommit failures as uncertain. Encryption is still pending.

- B07 • The driver must invalidate before changes and supply trusted state. B08 must use the approval gate and verify the bytes and descriptor. No live output was tested.

- B12 • App startup and the daily tick are not wired yet. D09 must call them. A clock moved back across UTC midnight deletes future-dated rows.
