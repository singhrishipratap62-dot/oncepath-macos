import Core
import Foundation
import Synchronization

// Deterministic, memory-only doubles for the Core ports (A09).
//
// Every double is synthetic and in-process. Time moves only when a test advances it, and an
// asynchronous completion finishes only when the test releases it, in the order the test picks.
// Nothing here reaches the disk, the network, a process, a window or any system service, and
// nothing mints a Ticket. Admission therefore denies by default.

// MARK: - Recorded dispatches

/// One call that reached a double. Payloads are the synthetic values that crossed the port.
public enum Dispatch: Sendable {
    case sleep(untilMs: UInt64)
    case select(InputKind, RunKey)
    case dispose(RunKey)
    case recognize(EvidenceRef)
    case capabilities
    case propose(PlanRequest)
    case invalidate(Reason)
    case admit(Effect, nowMs: UInt64)
    case prepare(Target, byteCount: Int)
    case publish(Stage)
    case verify(Receipt)
    case reveal(Receipt)
    case handle(Command)
    case snapshot(project: UUID)
    case transact(Change, expected: Revision)
    case forget(MemoryScope)
    case export(MemoryScope)

    public var name: String {
        switch self {
        case .sleep: "sleep"
        case .select: "select"
        case .dispose: "dispose"
        case .recognize: "recognize"
        case .capabilities: "capabilities"
        case .propose: "propose"
        case .invalidate: "invalidate"
        case .admit: "admit"
        case .prepare: "prepare"
        case .publish: "publish"
        case .verify: "verify"
        case .reveal: "reveal"
        case .handle: "handle"
        case .snapshot: "snapshot"
        case .transact: "transact"
        case .forget: "forget"
        case .export: "export"
        }
    }
}

/// An ordered record shared by any number of doubles, so a test sees cross-port order.
public final class DispatchLog: Sendable {
    private let storage = Mutex<[Dispatch]>([])

    public init() {}

    public func record(_ dispatch: Dispatch) {
        storage.withLock { $0.append(dispatch) }
    }

    public var entries: [Dispatch] { storage.withLock { $0 } }
    public var names: [String] { entries.map(\.name) }
    public var count: Int { storage.withLock { $0.count } }

    public func clear() {
        storage.withLock { $0.removeAll() }
    }
}

// MARK: - Deterministic identifiers and fingerprints

/// Counter-based UUIDs: the same sequence on every run.
public final class IDSource: Sendable {
    private let counter = Mutex<UInt64>(0)
    private let namespace: UInt8

    public init(namespace: UInt8 = 0) {
        self.namespace = namespace
    }

    public func next() -> UUID {
        let n = counter.withLock { value -> UInt64 in
            value += 1
            return value
        }
        return Self.uuid(namespace: namespace, n)
    }

    public static func uuid(namespace: UInt8 = 0, _ n: UInt64) -> UUID {
        UUID(uuid: (
            0xA9, namespace, 0, 0, 0, 0, 0, 0,
            UInt8(truncatingIfNeeded: n >> 56), UInt8(truncatingIfNeeded: n >> 48),
            UInt8(truncatingIfNeeded: n >> 40), UInt8(truncatingIfNeeded: n >> 32),
            UInt8(truncatingIfNeeded: n >> 24), UInt8(truncatingIfNeeded: n >> 16),
            UInt8(truncatingIfNeeded: n >> 8), UInt8(truncatingIfNeeded: n)
        ))
    }
}

/// A 32-byte stand-in for a content digest. It is deterministic and not cryptographic.
public enum FakeDigest {
    public static func fingerprint(_ data: Data) -> Data {
        var lanes: [UInt64] = [
            0xcbf2_9ce4_8422_2325, 0x8422_2325_cbf2_9ce4, 0x9e37_79b9_7f4a_7c15, 0xff51_afd7_ed55_8ccd
        ]
        for byte in data {
            for index in lanes.indices {
                lanes[index] = (lanes[index] ^ UInt64(byte) &+ UInt64(index)) &* 0x0000_0100_0000_01b3
            }
        }
        var out = Data()
        for lane in lanes {
            for shift in stride(from: 56, through: 0, by: -8) {
                out.append(UInt8(truncatingIfNeeded: lane >> UInt64(shift)))
            }
        }
        return out
    }
}

// MARK: - Suspended completions

/// Parks callers until the test releases each one by number, tag or deadline.
/// Cancelling a parked caller resumes it with `.interrupted`.
public final class Suspension<Value: Sendable>: Sendable {
    public struct Entry: Sendable, Equatable {
        public let seq: UInt64
        public let tag: String
        public let info: UInt64
    }

    private enum Outcome: Sendable {
        case value(Value)
        case failure(Reason)
    }

    private struct Slot: Sendable {
        let entry: Entry
        let resume: CheckedContinuation<Outcome, Never>
    }

    private struct Watcher: Sendable {
        let count: Int
        let resume: CheckedContinuation<Void, Never>
    }

    private struct State: Sendable {
        var nextSeq: UInt64 = 1
        var nextWatcher: UInt64 = 1
        var slots: [UInt64: Slot] = [:]
        var cancelled: Set<UInt64> = []
        var watchers: [UInt64: Watcher] = [:]
        var released: [UInt64] = []
    }

    private let state = Mutex<State>(State())

    public init() {}

    /// Suspends until released. `immediately` runs under the registration lock and, when it
    /// returns a value, completes the call without parking. That closes the gap between a
    /// readiness check and parking.
    public func park(tag: String = "", info: UInt64 = 0,
                     immediately: (@Sendable () -> Value?)? = nil) async throws(Reason) -> Value {
        let seq = state.withLock { (s: inout State) -> UInt64 in
            let n = s.nextSeq
            s.nextSeq += 1
            return n
        }
        let entry = Entry(seq: seq, tag: tag, info: info)
        let outcome: Outcome = await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Outcome, Never>) in
                let step = state.withLock { (s: inout State) -> (Outcome?, [CheckedContinuation<Void, Never>]) in
                    if s.cancelled.remove(seq) != nil { return (.failure(.interrupted), []) }
                    if let value = immediately?() { return (.value(value), []) }
                    s.slots[seq] = Slot(entry: entry, resume: continuation)
                    let ready = s.watchers.filter { $0.value.count <= s.slots.count }
                    for key in ready.keys { s.watchers[key] = nil }
                    return (nil, ready.values.map(\.resume))
                }
                if let immediate = step.0 { continuation.resume(returning: immediate) }
                for watcher in step.1 { watcher.resume() }
            }
        } onCancel: {
            let waiting = state.withLock { (s: inout State) -> CheckedContinuation<Outcome, Never>? in
                if let slot = s.slots.removeValue(forKey: seq) { return slot.resume }
                s.cancelled.insert(seq)
                return nil
            }
            waiting?.resume(returning: .failure(.interrupted))
        }
        switch outcome {
        case .value(let value): return value
        case .failure(let reason): throw reason
        }
    }

    /// Parked callers in arrival order.
    public var parked: [Entry] {
        state.withLock { (s: inout State) -> [Entry] in
            s.slots.values.map(\.entry).sorted { $0.seq < $1.seq }
        }
    }

    public var parkedCount: Int { state.withLock { $0.slots.count } }

    /// Sequence numbers in the order the test released them.
    public var releasedOrder: [UInt64] { state.withLock { $0.released } }

    @discardableResult
    public func resume(seq: UInt64, returning value: Value) -> Bool {
        finish(seq, .value(value))
    }

    @discardableResult
    public func fail(seq: UInt64, with reason: Reason) -> Bool {
        finish(seq, .failure(reason))
    }

    /// Releases the earliest caller parked under `tag`.
    @discardableResult
    public func resume(tag: String, returning value: Value) -> Bool {
        guard let entry = parked.first(where: { $0.tag == tag }) else { return false }
        return resume(seq: entry.seq, returning: value)
    }

    /// Returns once at least `count` callers are parked. No polling and no timeout: it waits
    /// forever if that many callers never arrive.
    public func untilParked(_ count: Int) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let ready = state.withLock { (s: inout State) -> Bool in
                if s.slots.count >= count { return true }
                s.watchers[s.nextWatcher] = Watcher(count: count, resume: continuation)
                s.nextWatcher += 1
                return false
            }
            if ready { continuation.resume() }
        }
    }

    private func finish(_ seq: UInt64, _ outcome: Outcome) -> Bool {
        let slot = state.withLock { (s: inout State) -> Slot? in
            guard let slot = s.slots.removeValue(forKey: seq) else { return nil }
            s.released.append(seq)
            return slot
        }
        guard let slot else { return false }
        slot.resume.resume(returning: outcome)
        return true
    }
}

// MARK: - Planned outcomes

/// A queue of planned results for one port method. Each call takes the next step. When the
/// queue is empty the method's own default applies. A suspended step parks the call until the
/// test releases it with an explicit result.
public final class Responder<Value: Sendable, Failure: Error & Sendable>: Sendable {
    public typealias Outcome = Result<Value, Failure>

    public enum Step: Sendable {
        case succeed(Value)
        case fail(Failure)
        case suspend(tag: String = "")
    }

    private let queue = Mutex<[Step]>([])
    private let interrupted: Failure
    public let suspension = Suspension<Outcome>()

    /// `interrupted` is the failure a cancelled, suspended call reports.
    public init(interrupted: Failure) {
        self.interrupted = interrupted
    }

    public func plan(_ steps: Step...) {
        queue.withLock { $0.append(contentsOf: steps) }
    }

    public var plannedCount: Int { queue.withLock { $0.count } }

    func resolve(default fallback: @autoclosure () -> Outcome) async -> Outcome {
        let step = queue.withLock { (q: inout [Step]) -> Step? in
            q.isEmpty ? nil : q.removeFirst()
        }
        switch step {
        case nil: return fallback()
        case .succeed(let value)?: return .success(value)
        case .fail(let failure)?: return .failure(failure)
        case .suspend(let tag)?:
            do {
                return try await suspension.park(tag: tag)
            } catch {
                return .failure(interrupted)
            }
        }
    }
}

// MARK: - Manual clock

/// Time moves only through `advance`. Monotonic milliseconds and UTC seconds are separate, and
/// `setUTC` moves the wall clock alone, as a clock correction would.
public final class ManualClock: RunClock {
    private struct Time: Sendable {
        var ms: UInt64
        var utcMs: Int64
    }

    private let time: Mutex<Time>
    private let sleepers = Suspension<Void>()
    public let log: DispatchLog

    public init(startMs: UInt64 = 0, utcSeconds: Int64 = 1_700_000_000, log: DispatchLog = DispatchLog()) {
        self.time = Mutex(Time(ms: startMs, utcMs: utcSeconds * 1000))
        self.log = log
    }

    public func nowMs() -> UInt64 { time.withLock { $0.ms } }
    public func utcSeconds() -> Int64 { time.withLock { $0.utcMs / 1000 } }

    public func sleep(untilMs deadline: UInt64) async throws(Reason) {
        log.record(.sleep(untilMs: deadline))
        try await sleepers.park(info: deadline, immediately: { [self] in
            nowMs() >= deadline ? () : nil
        })
    }

    /// Moves time forward and wakes every sleeper whose deadline has passed, earliest deadline
    /// first. Returns how many were woken. The wake-ups are issued in deadline order, but the order
    /// in which the woken tasks then run is up to the scheduler.
    @discardableResult
    public func advance(byMs delta: UInt64) -> Int {
        let now = time.withLock { (t: inout Time) -> UInt64 in
            let (sum, overflow) = t.ms.addingReportingOverflow(delta)
            t.ms = overflow ? .max : sum
            t.utcMs = t.utcMs.addingReportingOverflow(Int64(clamping: delta)).partialValue
            return t.ms
        }
        let due = sleepers.parked
            .filter { $0.info <= now }
            .sorted { ($0.info, $0.seq) < ($1.info, $1.seq) }
        var woken = 0
        for entry in due where sleepers.resume(seq: entry.seq, returning: ()) { woken += 1 }
        return woken
    }

    /// Advances to an absolute monotonic time. A target in the past changes nothing.
    @discardableResult
    public func advance(toMs target: UInt64) -> Int {
        let now = nowMs()
        return target > now ? advance(byMs: target - now) : 0
    }

    public func setUTC(seconds: Int64) {
        time.withLock { $0.utcMs = seconds * 1000 }
    }

    public var sleeperCount: Int { sleepers.parkedCount }
    public var pendingDeadlines: [UInt64] { sleepers.parked.map(\.info).sorted() }

    /// Returns once at least `count` sleepers are parked. It waits forever if that many sleepers
    /// never arrive.
    public func untilSleeping(_ count: Int) async {
        await sleepers.untilParked(count)
    }
}

// MARK: - Memory-only evidence

/// Synthetic images held only in memory: a reference and the lines the OCR double reports.
public final class MemoryEvidence: Sendable {
    private struct Item: Sendable {
        let ref: EvidenceRef
        let lines: [Line]
    }

    private let items = Mutex<[Item]>([])
    private let ids: IDSource

    public init(ids: IDSource = IDSource(namespace: 1)) {
        self.ids = ids
    }

    /// Adds one synthetic image of at most sixteen text lines.
    @discardableResult
    public func add(run: RunKey, lines literals: [String], confidence: Double = 1) -> EvidenceRef {
        precondition(literals.count <= 16, "A synthetic image holds at most sixteen lines.")
        let ref = EvidenceRef(run: run, id: ids.next())
        let height = 1.0 / 16.0
        let lines = literals.enumerated().compactMap { index, literal -> Line? in
            guard let rect = NormalizedRect(x: 0, y: Double(index) * height, width: 1, height: height)
            else { return nil }
            return Line(id: LineID(ref: ref, sourceOrdinal: 0, ordinal: index), literal: literal,
                        rect: rect, confidence: confidence)
        }
        precondition(lines.count == literals.count, "Synthetic geometry must be valid.")
        items.withLock { $0.append(Item(ref: ref, lines: lines)) }
        return ref
    }

    public func lines(for ref: EvidenceRef) -> [Line]? {
        items.withLock { $0.first { $0.ref == ref }?.lines }
    }

    public func refs(run: RunKey) -> [EvidenceRef] {
        items.withLock { $0.map(\.ref).filter { $0.run == run } }
    }

    public var count: Int { items.withLock { $0.count } }

    func remove(run: RunKey) {
        items.withLock { $0.removeAll { $0.ref.run == run } }
    }
}

// MARK: - Port doubles

/// Selection returns the evidence held for the run. Disposal discards it.
public final class FakeInput: Input {
    public let log: DispatchLog
    public let evidence: MemoryEvidence
    public let selections = Responder<[EvidenceRef], Reason>(interrupted: .interrupted)

    public init(evidence: MemoryEvidence = MemoryEvidence(), log: DispatchLog = DispatchLog()) {
        self.evidence = evidence
        self.log = log
    }

    public func select(kind: InputKind, run: RunKey) async throws(Reason) -> [EvidenceRef] {
        log.record(.select(kind, run))
        let refs = evidence.refs(run: run)
        switch await selections.resolve(default: refs.isEmpty ? .failure(.unavailable) : .success(refs)) {
        case .success(let value): return value
        case .failure(let reason): throw reason
        }
    }

    public func dispose(run: RunKey) async {
        log.record(.dispose(run))
        evidence.remove(run: run)
    }
}

/// Reports the lines of in-memory evidence. A disposed or unknown reference is stale.
public final class FakeOCR: OCR {
    public let log: DispatchLog
    public let evidence: MemoryEvidence
    public let results = Responder<[Line], Reason>(interrupted: .interrupted)

    public init(evidence: MemoryEvidence, log: DispatchLog = DispatchLog()) {
        self.evidence = evidence
        self.log = log
    }

    public func recognize(_ ref: EvidenceRef) async throws(Reason) -> [Line] {
        log.record(.recognize(ref))
        let known: Result<[Line], Reason> = evidence.lines(for: ref).map { .success($0) } ?? .failure(.stale)
        switch await results.resolve(default: known) {
        case .success(let value): return value
        case .failure(let reason): throw reason
        }
    }
}

/// Unavailable until a test plans a proposal: `capabilities()` reports `.unavailable(.unavailable)`
/// by default and `propose` fails `.unavailable` until an outcome is planned. Call
/// `setAvailability(.available)` to report availability.
public final class FakePlanner: Planner {
    public let log: DispatchLog
    private let current: Mutex<Availability>
    public let proposals = Responder<Proposal, PlannerError>(interrupted: .cancelled)

    public init(availability: Availability = .unavailable(.unavailable), log: DispatchLog = DispatchLog()) {
        self.current = Mutex(availability)
        self.log = log
    }

    public func setAvailability(_ availability: Availability) {
        current.withLock { $0 = availability }
    }

    public func capabilities() -> Availability {
        log.record(.capabilities)
        return current.withLock { $0 }
    }

    public func propose(_ request: PlanRequest) async throws(PlannerError) -> Proposal {
        log.record(.propose(request))
        switch await proposals.resolve(default: .failure(.unavailable)) {
        case .success(let value): return value
        case .failure(let error): throw error
        }
    }
}

/// Denies every effect until a test plans a verdict. After `invalidate`, every admission fails
/// with the first invalidation reason. It never inspects a ticket and never creates one.
public final class FakeGate: Gate {
    public enum Verdict: Sendable {
        case permit
        case deny(Reason)
    }

    private struct State: Sendable {
        var plan: [Verdict] = []
        var invalidated: Reason?
    }

    public let log: DispatchLog
    private let state = Mutex<State>(State())

    public init(log: DispatchLog = DispatchLog()) {
        self.log = log
    }

    public func plan(_ verdicts: Verdict...) {
        state.withLock { $0.plan.append(contentsOf: verdicts) }
    }

    public var invalidation: Reason? { state.withLock { $0.invalidated } }

    public func invalidate(reason: Reason) {
        log.record(.invalidate(reason))
        state.withLock { if $0.invalidated == nil { $0.invalidated = reason } }
    }

    public func admit(_ ticket: Ticket, now: UInt64, effectID: Effect) throws(Reason) {
        log.record(.admit(effectID, nowMs: now))
        let refusal = state.withLock { (s: inout State) -> Reason? in
            if let reason = s.invalidated { return reason }
            if s.plan.isEmpty { return .denied }
            switch s.plan.removeFirst() {
            case .permit: return nil
            case .deny(let reason): return reason
            }
        }
        if let refusal { throw refusal }
    }
}

/// Stages and publishes into memory, then verifies against the held bytes.
public final class FakeWriter: Writer {
    private struct Memory: Sendable {
        var staged: [UUID: Data] = [:]
        var published: [UUID: Data] = [:]
    }

    public let log: DispatchLog
    public let prepares = Responder<Stage, Reason>(interrupted: .interrupted)
    public let publishes = Responder<Receipt, Reason>(interrupted: .interrupted)
    public let verifications = Responder<Verification, Reason>(interrupted: .interrupted)
    private let memory = Mutex<Memory>(Memory())
    private let ids = IDSource(namespace: 2)

    public init(log: DispatchLog = DispatchLog()) {
        self.log = log
    }

    public func publishedBytes(for receipt: Receipt) -> Data? {
        memory.withLock { $0.published[receipt.id] }
    }

    public var publishedCount: Int { memory.withLock { $0.published.count } }

    /// Replaces held bytes, so the next default verification reports a mismatch.
    public func tamper(_ receipt: Receipt, bytes: Data) {
        memory.withLock { $0.published[receipt.id] = bytes }
    }

    public func prepare(bytes: Data, target: Target, stageGrant: Ticket) async throws(Reason) -> Stage {
        log.record(.prepare(target, byteCount: bytes.count))
        let planned = await prepares.resolve(default: stage(bytes, target))
        switch planned {
        case .success(let value): return value
        case .failure(let reason): throw reason
        }
    }

    public func publish(_ stage: Stage, ticket: Ticket) async throws(Reason) -> Receipt {
        log.record(.publish(stage))
        switch await publishes.resolve(default: receipt(for: stage)) {
        case .success(let value): return value
        case .failure(let reason): throw reason
        }
    }

    public func verify(_ receipt: Receipt) async throws(Reason) -> Verification {
        log.record(.verify(receipt))
        switch await verifications.resolve(default: check(receipt)) {
        case .success(let value): return value
        case .failure(let reason): throw reason
        }
    }

    private func stage(_ bytes: Data, _ target: Target) -> Result<Stage, Reason> {
        guard let binding = OutputBinding(target: target, sha256: FakeDigest.fingerprint(bytes),
                                          byteCount: UInt64(bytes.count), recipeVersion: nil)
        else { return .failure(.invalid) }
        let stage = Stage(output: binding, id: ids.next())
        memory.withLock { $0.staged[stage.id] = bytes }
        return .success(stage)
    }

    private func receipt(for stage: Stage) -> Result<Receipt, Reason> {
        let receipt = Receipt(output: stage.output, id: ids.next())
        let moved = memory.withLock { (m: inout Memory) -> Bool in
            guard let bytes = m.staged.removeValue(forKey: stage.id) else { return false }
            m.published[receipt.id] = bytes
            return true
        }
        return moved ? .success(receipt) : .failure(.stale)
    }

    private func check(_ receipt: Receipt) -> Result<Verification, Reason> {
        let held = memory.withLock { $0.published[receipt.id] }
        guard let held, UInt64(held.count) == receipt.output.byteCount,
              FakeDigest.fingerprint(held) == receipt.output.sha256
        else { return .success(.unverified(.mismatch)) }
        return .success(.verified(receipt))
    }
}

/// Records the request. Nothing is shown or opened.
public final class FakeRevealer: Revealer {
    public let log: DispatchLog
    public let outcomes = Responder<Void, Reason>(interrupted: .interrupted)

    public init(log: DispatchLog = DispatchLog()) {
        self.log = log
    }

    public func reveal(_ receipt: Receipt, ticket: Ticket) async throws(Reason) {
        log.record(.reveal(receipt))
        if case .failure(let reason) = await outcomes.resolve(default: .success(())) { throw reason }
    }
}

/// Answers each command with the next planned projection. With no plan it reports a denied
/// failure for the command's run. Events appear only when a test emits them.
public final class FakeDriver: Driver {
    private struct Streams: Sendable {
        var next: UInt64 = 0
        var subscribers: [RunKey: [UInt64: AsyncStream<Event>.Continuation]] = [:]
    }

    public let log: DispatchLog
    public let responses = Responder<Projection, Reason>(interrupted: .interrupted)
    private let fallbackRun: RunKey
    private let streams = Mutex<Streams>(Streams())

    public init(fallbackRun: RunKey, log: DispatchLog = DispatchLog()) {
        self.fallbackRun = fallbackRun
        self.log = log
    }

    public func handle(_ command: Command) async -> Projection {
        log.record(.handle(command))
        switch await responses.resolve(default: .failure(.denied)) {
        case .success(let projection):
            return projection
        case .failure(let reason):
            let event = Event(run: Self.run(of: command) ?? fallbackRun, seq: 0, elapsedMs: 0,
                              kind: .failed, stage: .failed, reason: reason)
            return Projection(event: event)
        }
    }

    public func events(run: RunKey) -> AsyncStream<Event> {
        AsyncStream { continuation in
            let id = streams.withLock { (s: inout Streams) -> UInt64 in
                s.next += 1
                s.subscribers[run, default: [:]][s.next] = continuation
                return s.next
            }
            continuation.onTermination = { [self] _ in
                streams.withLock { (s: inout Streams) in s.subscribers[run]?[id] = nil }
            }
        }
    }

    public func emit(_ event: Event) {
        let key = RunKey(id: event.run, epoch: event.epoch)
        let targets = streams.withLock { (s: inout Streams) -> [AsyncStream<Event>.Continuation] in
            Array((s.subscribers[key] ?? [:]).values)
        }
        for target in targets { target.yield(event) }
    }

    public func finishEvents(run: RunKey) {
        let targets = streams.withLock { (s: inout Streams) -> [AsyncStream<Event>.Continuation] in
            let all = Array((s.subscribers[run] ?? [:]).values)
            s.subscribers[run] = nil
            return all
        }
        for target in targets { target.finish() }
    }

    private static func run(of command: Command) -> RunKey? {
        switch command {
        case .pick(let run, _), .cancelPicker(let run), .edit(let run, _, _),
             .requestPreview(let run, _), .approve(let run, _, _), .reveal(let run),
             .saveWorkflow(let run, _):
            return run
        case .begin, .stop, .setPreference, .forget, .disableObservation:
            return nil
        }
    }
}

/// An in-memory project store with optimistic versions. A project must be seeded first.
public actor FakeStore: Store {
    public struct SavedRecipe: Sendable, Equatable {
        public let id: UUID
        public let recipe: RecipeV1
    }

    public nonisolated let log: DispatchLog
    private var snapshots: [UUID: Snapshot] = [:]
    private var recipes: [UUID: [SavedRecipe]] = [:]
    private var failures: [Reason] = []
    private let ids = IDSource(namespace: 3)

    public init(log: DispatchLog = DispatchLog()) {
        self.log = log
    }

    public func seed(_ snapshot: Snapshot) {
        snapshots[snapshot.project] = snapshot
    }

    /// The next store call fails with this reason before touching any state.
    public func failNext(_ reason: Reason) {
        failures.append(reason)
    }

    public func savedRecipes(project: UUID) -> [SavedRecipe] {
        recipes[project] ?? []
    }

    public func snapshot(project: UUID) async throws(Reason) -> Snapshot {
        log.record(.snapshot(project: project))
        if !failures.isEmpty { throw failures.removeFirst() }
        guard let found = snapshots[project] else { throw .unavailable }
        return found
    }

    public func transact(_ change: Change, expectedVersion: Revision) async throws(Reason) -> Snapshot {
        log.record(.transact(change, expected: expectedVersion))
        if !failures.isEmpty { throw failures.removeFirst() }
        let project = Self.project(of: change)
        guard let current = snapshots[project] else { throw .unavailable }
        guard current.version == expectedVersion else { throw .stale }
        var grouping = current.grouping
        var observation = current.observationEnabled
        switch change {
        case .preference(_, let value): grouping = value
        case .observation(_, let enabled): observation = enabled
        case .save(_, let recipe, _):
            recipes[project, default: []].append(SavedRecipe(id: ids.next(), recipe: recipe))
        }
        let next = Snapshot(project: project, version: Revision(rawValue: current.version.rawValue + 1),
                            grouping: grouping, observationEnabled: observation)
        snapshots[project] = next
        return next
    }

    public func forget(_ scope: MemoryScope) async throws(Reason) {
        log.record(.forget(scope))
        if !failures.isEmpty { throw failures.removeFirst() }
        switch scope {
        case .project(let project):
            snapshots[project] = nil
            recipes[project] = nil
        case .preference(let project):
            guard let current = snapshots[project] else { throw .unavailable }
            snapshots[project] = Snapshot(
                project: project, version: Revision(rawValue: current.version.rawValue + 1),
                grouping: nil, observationEnabled: current.observationEnabled)
        case .recipe(let project, let id):
            recipes[project]?.removeAll { $0.id == id }
        }
    }

    public func export(_ scope: MemoryScope) async throws(Reason) -> Grouping {
        log.record(.export(scope))
        if !failures.isEmpty { throw failures.removeFirst() }
        guard case .preference(let project) = scope else { throw .unsupported }
        guard let value = snapshots[project]?.grouping else { throw .unavailable }
        return value
    }

    private static func project(of change: Change) -> UUID {
        switch change {
        case .preference(let project, _), .observation(let project, _), .save(let project, _, _):
            return project
        }
    }
}
