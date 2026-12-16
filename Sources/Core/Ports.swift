import Foundation

// MARK: - Time and redacted events

public protocol RunClock: Sendable {
    func nowMs() -> UInt64
    func sleep(untilMs deadline: UInt64) async throws(Reason)
    func utcSeconds() -> Int64
}

public enum Reason: String, Error, Sendable, Encodable {
    case denied, expired, unsupported, ambiguous, stale, budget, unavailable
    case invalid, io, mismatch, interrupted
}

public enum RunStage: String, Sendable, Encodable {
    case begin, selecting, reading, proposing, reviewing, awaitingApproval
    case staging, publishing, verifying, verified, guided, blocked, partial, stopped, failed, unknown
}

/// No associated values from projections, native errors or provider responses.
public struct Event: Sendable, Encodable {
    public enum Kind: String, Sendable, Encodable {
        case state, indicator, reviewReady, approvalNeeded, committed, verified, interrupted, failed, closed
    }

    public let v = 1
    public let run: UUID
    public let epoch: UInt64
    public let seq: UInt64
    public let elapsedMs: UInt64
    public let kind: Kind
    public let stage: RunStage
    public let reason: Reason?

    public init(run: RunKey, seq: UInt64, elapsedMs: UInt64, kind: Kind, stage: RunStage,
                reason: Reason? = nil) {
        self.run = run.id
        self.epoch = run.epoch
        self.seq = seq
        self.elapsedMs = elapsedMs
        self.kind = kind
        self.stage = stage
        self.reason = reason
    }
}

// MARK: - Evidence and local proposals

public protocol Input: Sendable {
    func select(kind: InputKind, run: RunKey) async throws(Reason) -> [EvidenceRef]
    func dispose(run: RunKey) async
}

public struct LineID: Hashable, Sendable {
    public let ref: EvidenceRef
    public let sourceOrdinal: Int
    public let ordinal: Int

    public init(ref: EvidenceRef, sourceOrdinal: Int, ordinal: Int) {
        self.ref = ref
        self.sourceOrdinal = sourceOrdinal
        self.ordinal = ordinal
    }
}

public struct Line: Sendable {
    public let id: LineID
    public let literal: String
    public let rect: NormalizedRect
    public let confidence: Double

    public init?(id: LineID, literal: String, rect: NormalizedRect, confidence: Double) {
        guard (0...1).contains(confidence) else { return nil }
        self.id = id
        self.literal = literal
        self.rect = rect
        self.confidence = confidence
    }
}

public protocol OCR: Sendable {
    func recognize(_ ref: EvidenceRef) async throws(Reason) -> [Line]
}

public enum PlannerError: Error, Sendable {
    case unavailable, unsupportedLocale, refused, tooLarge, invalidSchema, timedOut
    case cancelled, authRequired, capped
}

public enum Availability: Sendable {
    case available
    case unavailable(PlannerError)
}

public struct PlanRequest: Sendable {
    /// Classification indices are local to this batch. No geometry or native identities.
    public enum Role: Sendable {
        case intent(instruction: String)
        case classify(lines: [String])
    }

    public let schema = 1
    public let run: RunKey
    public let allowed: OrderedSections
    public let role: Role

    public init(run: RunKey, allowed: OrderedSections, role: Role) {
        self.run = run
        self.allowed = allowed
        self.role = role
    }
}

public enum Proposal: Sendable {
    /// Preserve repetitions for independent validation. Never silently deduplicate.
    public enum Assignment: Sendable {
        case assign(index: Int, section: Section)
        case omit(index: Int)
    }

    case intent(run: RunKey, sections: OrderedSections, grouping: Grouping?)
    case classification(run: RunKey, assignments: [Assignment])
}

public protocol Planner: Sendable {
    func capabilities() -> Availability
    func propose(_ request: PlanRequest) async throws(PlannerError) -> Proposal
}

// MARK: - Review and native commands

public struct Draft: Sendable {
    public struct Row: Sendable {
        public enum Status: Sendable {
            case unresolved, excluded
            case included(Section)
        }

        public let line: Line
        public let correction: String?
        public let status: Status
    }

    public let scope: Scope
    public let revision: Revision
    public let sections: OrderedSections
    public let skipped: Set<Section>
    public let grouping: Grouping
    public let rows: [Row]
}

public enum Edit: Sendable {
    case correct(LineID, literal: String)
    case include(LineID, section: Section)
    case exclude(LineID)
    case skipSection(Section)
    case reorder(OrderedSections)
    case move(LineID, to: Int)
    case group(Grouping)
    case reset
}

/// The preview ID identifies a frozen review. It never authorizes a write.
public struct Preview: Sendable {
    public let id: UUID
    public let revision: Revision
    public let target: Target
    public let bytes: Data
}

public struct Projection: Sendable {
    public let event: Event
    public let draft: Draft?
    public let preview: Preview?

    public init(event: Event, draft: Draft? = nil, preview: Preview? = nil) {
        self.event = event
        self.draft = draft
        self.preview = preview
    }
}

public enum Command: Sendable {
    public enum Task: Sendable {
        case teach(instruction: String)
        case doIt(instruction: String)
        case replay(recipeID: UUID, version: Revision)
    }

    case begin(project: UUID, task: Task)
    case pick(RunKey, InputKind)
    case cancelPicker(RunKey)
    case edit(RunKey, Revision, Edit)
    case requestPreview(RunKey, Revision)
    case approve(RunKey, Revision, previewID: UUID)
    case stop
    case reveal(RunKey)
    case saveWorkflow(RunKey, Choices)
    case setPreference(project: UUID, grouping: Grouping, expectedVersion: Revision)
    case forget(MemoryScope)
    case disableObservation(project: UUID)
}

public protocol Driver: Sendable {
    func handle(_ command: Command) async -> Projection
    func events(run: RunKey) -> AsyncStream<Event>
}

// MARK: - Effect admission

public struct Target: Hashable, Sendable {
    public enum Purpose: Sendable {
        case handoff, preferenceExport
    }

    public let run: RunKey
    public let id: UUID
    public let purpose: Purpose

    public init(run: RunKey, id: UUID, purpose: Purpose) {
        self.run = run
        self.id = id
        self.purpose = purpose
    }
}

public struct OutputBinding: Sendable, Equatable {
    public let target: Target
    public let sha256: Data
    public let byteCount: UInt64
    public let recipeVersion: Revision?

    public init?(target: Target, sha256: Data, byteCount: UInt64, recipeVersion: Revision?) {
        guard sha256.count == 32 else { return nil }
        self.target = target
        self.sha256 = sha256
        self.byteCount = byteCount
        self.recipeVersion = recipeVersion
    }
}

/// MacPorts retains the descriptor and object identity behind these opaque IDs.
public struct Stage: Sendable, Equatable {
    public let output: OutputBinding
    public let id: UUID

    public init(output: OutputBinding, id: UUID) {
        self.output = output
        self.id = id
    }
}

public struct Receipt: Sendable, Equatable {
    public let output: OutputBinding
    public let id: UUID

    public init(output: OutputBinding, id: UUID) {
        self.output = output
        self.id = id
    }
}

public enum Verification: Sendable {
    case verified(Receipt)
    case unverified(Reason)
}

public enum Effect: Sendable, Equatable {
    case select(InputKind)
    case recognize(EvidenceRef)
    case propose
    case stage(OutputBinding)
    case publish(Stage)
    case reveal(Receipt)
    case saveWorkflow
    case setPreference
    case forget(MemoryScope)
}

/// The synthesized initializer is internal to Core for the future approval issuer.
/// No public initializer, serialization, or grant in a command, proposal or projection.
public struct Ticket: Sendable {
    let sessionID: UUID
    let scope: Scope
    let revision: Revision
    let effect: Effect
    let expiresAtMs: UInt64
    let nonce: UUID
}

public struct ReviewSummary: Sendable {
    public let scope: Scope
    public let revision: Revision
    public let effect: Effect
}

public enum Decision: Sendable {
    case deny(Reason)
    case needsReview(ReviewSummary)
    case permitted(Ticket)
}

/// Compare the actual operation and resource to the ticket under the Stop fence.
/// Invalidate synchronously before scheduling teardown. Admission never performs I/O.
public protocol Gate: Sendable {
    func invalidate(reason: Reason)
    func admit(_ ticket: Ticket, now: UInt64, effectID: Effect) throws(Reason)
}

public protocol Writer: Sendable {
    func prepare(bytes: Data, target: Target, stageGrant: Ticket) async throws(Reason) -> Stage
    func publish(_ stage: Stage, ticket: Ticket) async throws(Reason) -> Receipt
    func verify(_ receipt: Receipt) async throws(Reason) -> Verification
}

public protocol Revealer: Sendable {
    /// Success means the request was dispatched after rechecking identity and bytes.
    func reveal(_ receipt: Receipt, ticket: Ticket) async throws(Reason)
}

// MARK: - Recipe body and project storage

public enum GroupingPolicy: String, Sendable, Encodable {
    case section, source, projectDefault
}

/// Only the portable body. F01 owns strict validation of external bytes before construction.
public struct RecipeV1: Sendable, Encodable, Equatable {
    public enum Step: String, Sendable, Encodable {
        case readLines, selectEvidence, review, createText, verify
    }

    public let schema = 1
    public let input = "freshImages"
    public let sections: OrderedSections
    public let grouping: GroupingPolicy
    public let steps: [Step] = [.readLines, .selectEvidence, .review, .createText, .verify]

    public init(sections: OrderedSections, grouping: GroupingPolicy) {
        self.sections = sections
        self.grouping = grouping
    }
}

public struct Choices: Sendable {
    public enum Category: String, Sendable {
        case project, meeting, other
    }

    public let title: String
    public let category: Category
    public let grouping: GroupingPolicy

    public init(title: String, category: Category, grouping: GroupingPolicy) {
        self.title = title
        self.category = category
        self.grouping = grouping
    }
}

public enum MemoryScope: Equatable, Sendable {
    case project(UUID)
    case preference(project: UUID)
    case recipe(project: UUID, id: UUID)
}

public struct Snapshot: Sendable {
    public let project: UUID
    public let version: Revision
    public let grouping: Grouping?
    public let observationEnabled: Bool

    public init(project: UUID, version: Revision, grouping: Grouping?, observationEnabled: Bool) {
        self.project = project
        self.version = version
        self.grouping = grouping
        self.observationEnabled = observationEnabled
    }
}

public enum Change: Sendable {
    case preference(project: UUID, grouping: Grouping)
    case observation(project: UUID, enabled: Bool)
    case save(project: UUID, recipe: RecipeV1, choices: Choices)
}

public protocol Store: Actor {
    func snapshot(project: UUID) async throws(Reason) -> Snapshot
    func transact(_ change: Change, expectedVersion: Revision) async throws(Reason) -> Snapshot
    func forget(_ scope: MemoryScope) async throws(Reason)
    /// Returns the selected value for review. Only Writer can publish an export.
    func export(_ scope: MemoryScope) async throws(Reason) -> Grouping
}

// MARK: - Core operations

// Concrete function signatures keep internal logic independent of native adapters.
struct ApprovedLines: Sendable {
    let rows: [Draft.Row]
    let grouping: Grouping
}

/// In-memory evidence for the compiler to check against the active run.
/// A receipt alone cannot establish eligibility to learn.
struct VerifiedTrace: Sendable {
    let scope: Scope
    let outcome: RunStage
    let verification: Verification
    let sections: OrderedSections
    let grouping: Grouping
    let skipped: Set<Section>
}

struct DraftPlan: Sendable {
    let inputs: [EvidenceRef]
    let sections: OrderedSections
    let grouping: GroupingPolicy
}

struct Shape: Sendable {
    let project: UUID
    let sections: OrderedSections
    let grouping: GroupingPolicy
    let input: InputKind
}

struct VerifiedShape: Sendable {
    let run: RunKey
    let shape: Shape
}

struct Explanation: Sendable {
    let shape: Shape
    let count: Int
}

struct Policy: Sendable {
    let assess: @Sendable (Effect, Scope, Revision) -> Decision
}

struct Review: Sendable {
    let reduce: @Sendable (Draft, Edit) throws(Reason) -> Draft
    let render: @Sendable (ApprovedLines, RecipeV1) throws(Reason) -> Data
}

struct Recipes: Sendable {
    let compile: @Sendable (VerifiedTrace, Choices) throws(Reason) -> RecipeV1
    let bind: @Sendable (RecipeV1, [EvidenceRef]) throws(Reason) -> DraftPlan
}

struct Suggestions: Sendable {
    let record: @Sendable (VerifiedShape, Int64) async throws(Reason) -> Void
    let candidate: @Sendable (Shape, Int64) async throws(Reason) -> Explanation?
}
