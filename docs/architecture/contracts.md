# Boundary contracts v1

Lock field names before parallel work. Durations use monotonic milliseconds in process. Stored dates are UTC seconds. All handles are run-scoped opaque UUIDs. No paths, image data, labels, filenames or credentials in persisted events. Native side tables own pixels, descriptors, staging and identity. Values crossing actors are immutable and Sendable. Unknown cases fail closed.

## Ports and effects

| Owner | Required interface | Invariant |
|---|---|---|
| Core.Domain | `RunKey(id,epoch:uint64)`, `Section(decision,action,blocker,question,all)`, `Grouping(section,source)`, `Mode(teach,doIt,replay)` | all is exclusive. Order is significant. Empty sets invalid. |
| Core.Driver | `handle(Command) async -> Projection`, `events(run) -> AsyncStream<Event>` | Only typed UI commands. Subscribers cannot dispatch actions. One terminal event per run. |
| Core.Policy | `assess(Effect,Scope,Revision) -> deny(reason) / needsReview(summary) / permitted(ticket)` | User restrictions intersect capabilities. No model-issued permit. Teach prohibits writes and reveal. |
| MacPorts.Input | `select(kind,run) async throws -> [EvidenceRef]`, `dispose(run)` | Fresh user picker every run. Kind files or window. Never persist grants. |
| MacPorts.OCR | `recognize(ref) async throws -> [Line]` | Line has source ordinal, ordinal, literal, normalized rect and confidence. Text is untrusted. No effect methods. |
| MacPorts.Planner | `capabilities() -> Availability`, `propose(PlanRequest) async throws -> Proposal` | Bounded enum intent or assignments of existing IDs. Unknown ID, extra field or repetition invalidates batch. |
| Core.Review | `reduce(Draft,Edit) -> Draft`, `render(ApprovedLines,Recipe) -> Data` | Revision increments on any edit. UTF-8 NFC, LF, exactly one final newline. No markup. |
| Core.Gate | `invalidate(reason)`, `admit(ticket,now,effectID) throws` | Ticket binds session, effect, revision, payload hash, resource, expiry and nonce. One irrevocable admission. No file IO under the lock. |
| MacPorts.Writer | `prepare(bytes,target,stageGrant) -> Stage`, `publish(stage,ticket) -> Receipt`, `verify(receipt) -> Verification` | Freeze destination before preview. Use separate single-use staging and final admissions derived from the same consent. No user path. Verify file identity, SHA-256 and byte count. Receipt never asserts semantic correctness. |
| Core.Recipes | `compile(VerifiedTrace,Choices) -> RecipeV1`, `bind(recipe,newInput) -> DraftPlan` | Deterministic reconstruction. Save requires separate UI decision. |
| MacPorts.Store | `snapshot(project)`, `transact(change,expectedVersion)`, `forget(scope)`, `export(scope)` | Actor-serialized transactions. No stale writes. Local plaintext export requires preview and grant. |
| Core.Suggestions | `record(verifiedShape,day)`, `candidate(shape,today) -> Explanation?` | Disabled by default. Never generates authority. |

### Commands and events

`begin → selecting → reading → proposing → reviewing → awaitingApproval → staging → publishing → verifying → verified`. Deterministic replay may skip proposing. Teach ends at reviewing with `guided`. Editing returns to reviewing. A blocked prerequisite can only return to selecting or reviewing after explicit resolution. A post-commit interruption ends in `partial` unless verification succeeded. Terminal alternatives are `stopped`, `failed` and `unknown`. Saving is a separate transaction from verified. A failed save leaves the run verified and the old recipe intact.

Commands include Begin, Pick, CancelPicker, Correct, Exclude, SkipSection, Approve, Stop, Reveal, SaveWorkflow, SetPreference, Forget and DisableObservation. Event envelope `{v:1,run,epoch,seq,elapsedMs,kind,stage,reason?}` with monotonically increasing sequence. Kinds are state, indicator, reviewReady, approvalNeeded, committed, verified, interrupted, failed and closed. Only stable reason codes (denied, expired, unsupported, ambiguous, stale, budget, unavailable, invalid, io, mismatch, interrupted). No arbitrary exception messages or provider prose. Coalesce progress only. Preserve terminal and approval transitions and allow snapshot recovery after a dropped subscriber. UI projections with evidence are transient and distinct from redacted events.

### Persistence schema

SQLite foreign keys on, prepared parameters, single writer, transaction per change, version via user_version. Validate migrations on synthetic old stores, roll back on interruption. Protect directory 0700 and files 0600 including sidecars. Encrypt private metadata before binding. Use AES-GCM random fresh nonce per write and authenticated type, schema, ID and revision. Unique local non-sync login Keychain item holds the random key. Fail closed on tag or key failure. Rebuild access prompts require user review. No plaintext fallback.

| Table | Key and fields | Retention |
|---|---|---|
| projects | id PK, sealedName, revision | Optional, until erased. Session-only project by default. |
| preferences | (projectId,key) PK, sealedValue, source enum, revision, updated | Only opt-in grouping. Delete cascades on project removal. |
| recipes | (id,version) PK, sealedBody, sealedTitle, category enum, provenance, created, state | Until user removes all versions. Builtins derive from bundled allowlist. |
| journal | run PK, randomStageId, randomTargetId, objectIdentity, phase, sealedDigest, byteCount, updated | Minimal crash reconciliation only. Purge after reconciliation, no replay. |
| audit | run PK, day, outcome, stage, durationBucket, errorCode | Redacted for 7 days or earlier clear. No join to evidence or project name. |
| patterns | (projectId,shape,day) PK, count | Seven UTC calendar days, erase on disable. |
| mutes | (projectId,shape) PK, mutedUntil | Independent 14-day suppression. Erase on disable. No screenshot or text. |

On erase invalidate active snapshots and permits before committing. Remove dependent counts, caches and revisions, checkpoint WAL and test closed/reopened database. Avoid forensic erasure promises for SSDs and backups. Keep output documents distinct from app memory. Reveal retained output location and let the user manage files. Plaintext export is user-owned data and cannot be recalled. No backup of session content. Never migrate a newer unsupported store in place.
