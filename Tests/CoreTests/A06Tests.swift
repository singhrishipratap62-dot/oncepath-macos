import Core
import Foundation
import Testing

// A normal client import must suffice for every adapter. No OS resources or minted tickets.
private struct SyntheticPorts: Input, OCR, Planner, Writer, Revealer, Driver, Gate, RunClock {
    let ref: EvidenceRef

    func nowMs() -> UInt64 { 42 }
    func utcSeconds() -> Int64 { 86_400 }
    func sleep(untilMs deadline: UInt64) async throws(Reason) {
        if deadline > nowMs() { throw .interrupted }
    }

    func select(kind: InputKind, run: RunKey) async throws(Reason) -> [EvidenceRef] {
        guard ref.run == run else { throw .stale }
        return [ref]
    }

    func dispose(run: RunKey) async {}

    func recognize(_ ref: EvidenceRef) async throws(Reason) -> [Line] {
        guard ref == self.ref else { throw .stale }
        return []
    }

    func capabilities() -> Availability { .unavailable(.unsupportedLocale) }
    func propose(_ request: PlanRequest) async throws(PlannerError) -> Proposal {
        throw .unsupportedLocale
    }

    func invalidate(reason: Reason) {}
    func admit(_ ticket: Ticket, now: UInt64, effectID: Effect) throws(Reason) { throw .denied }

    func prepare(bytes: Data, target: Target, stageGrant: Ticket) async throws(Reason) -> Stage {
        throw .denied
    }

    func publish(_ stage: Stage, ticket: Ticket) async throws(Reason) -> Receipt { throw .denied }
    func verify(_ receipt: Receipt) async throws(Reason) -> Verification { .unverified(.mismatch) }
    func reveal(_ receipt: Receipt, ticket: Ticket) async throws(Reason) { throw .denied }

    func handle(_ command: Command) async -> Projection {
        Projection(event: Event(run: ref.run, seq: 1, elapsedMs: nowMs(), kind: .closed,
                                stage: .stopped, reason: .interrupted))
    }

    func events(run: RunKey) -> AsyncStream<Event> {
        AsyncStream { $0.finish() }
    }
}

private actor SyntheticStore: Store {
    func snapshot(project: UUID) async throws(Reason) -> Snapshot {
        Snapshot(project: project, version: Revision(rawValue: 0), grouping: nil, observationEnabled: false)
    }

    func transact(_ change: Change, expectedVersion: Revision) async throws(Reason) -> Snapshot {
        throw .stale
    }

    func forget(_ scope: MemoryScope) async throws(Reason) { throw .denied }
    func export(_ scope: MemoryScope) async throws(Reason) -> Grouping { throw .unavailable }
}

struct A06Tests {
    private let run = RunKey(id: UUID(), epoch: 7)

    @Test func adaptersPreserveRunAndTypedFailures() async throws {
        let ref = EvidenceRef(run: run, id: UUID())
        let ports = SyntheticPorts(ref: ref)
        let input: any Input = ports
        let ocr: any OCR = ports
        let planner: any Planner = ports
        let clock: any RunClock = ports
        let store: any Store = SyntheticStore()
        let selected = try await input.select(kind: .files, run: run)
        #expect(selected == [ref])
        let stale = RunKey(id: run.id, epoch: run.epoch - 1)
        await #expect(throws: Reason.stale) {
            try await ocr.recognize(EvidenceRef(run: stale, id: ref.id))
        }
        await input.dispose(run: run)

        let sections = try #require(OrderedSections([.action]))
        let request = PlanRequest(run: run, allowed: sections, role: .classify(lines: ["synthetic"]))
        await #expect(throws: PlannerError.unsupportedLocale) { try await planner.propose(request) }
        let snapshot = try await store.snapshot(project: UUID())
        #expect(!snapshot.observationEnabled)
        await #expect(throws: Reason.stale) {
            try await store.transact(.preference(project: snapshot.project, grouping: .source),
                                     expectedVersion: Revision(rawValue: 1))
        }
        #expect(clock.nowMs() == 42)
        #expect(clock.utcSeconds() == 86_400)
        await #expect(throws: Reason.interrupted) { try await clock.sleep(untilMs: 43) }
    }

    @Test func eventHasOnlyRedactedEnvelope() async throws {
        let driver: any Driver = SyntheticPorts(ref: EvidenceRef(run: run, id: UUID()))
        let projection = await driver.handle(.stop)
        let encoded = try JSONEncoder().encode(projection.event)
        let expected = """
        {"v":1,"run":"\(run.id.uuidString)","epoch":7,"seq":1,"elapsedMs":42,
         "kind":"closed","stage":"stopped","reason":"interrupted"}
        """
        let actual = try #require(JSONSerialization.jsonObject(with: encoded) as? NSDictionary)
        let reference = try #require(JSONSerialization.jsonObject(with: Data(expected.utf8)) as? NSDictionary)
        #expect(actual == reference)
        let initial = Event(run: run, seq: 0, elapsedMs: 0, kind: .state, stage: .begin)
        let envelope = try JSONSerialization.jsonObject(with: JSONEncoder().encode(initial))
        let fields = try #require(envelope as? NSDictionary)
        #expect(fields["reason"] == nil)
    }

    @Test func recipeContainsOnlyFixedBodyAndPolicy() throws {
        let sections = try #require(OrderedSections([.action, .decision]))
        let body = RecipeV1(sections: sections, grouping: .projectDefault)
        let encoded = try JSONEncoder().encode(body)
        let expected = """
        {"schema":1,"input":"freshImages","sections":["action","decision"],
         "grouping":"projectDefault","steps":["readLines","selectEvidence","review","createText","verify"]}
        """
        let actual = try #require(JSONSerialization.jsonObject(with: encoded) as? NSDictionary)
        let reference = try #require(JSONSerialization.jsonObject(with: Data(expected.utf8)) as? NSDictionary)
        #expect(actual == reference)
        #expect(Grouping(rawValue: body.grouping.rawValue) == nil)
        #expect(GroupingPolicy(rawValue: "source") == .source)
        #expect(GroupingPolicy(rawValue: "section") == .section)
        #expect(GroupingPolicy(rawValue: "unrecognized") == nil)
    }

    @Test func evidenceAndAssignmentsRemainUntrusted() throws {
        let ref = EvidenceRef(run: run, id: UUID())
        let id = LineID(ref: ref, sourceOrdinal: 1, ordinal: 1)
        let rect = try #require(NormalizedRect(x: 0, y: 0, width: 1, height: 1))
        for invalid in [-0.1, 1.1, .infinity, .nan] {
            #expect(Line(id: id, literal: "synthetic", rect: rect, confidence: invalid) == nil)
        }
        let proposal = Proposal.classification(run: run, assignments: [
            .assign(index: 0, section: .decision), .omit(index: 0),
        ])
        guard case .classification(let key, let assignments) = proposal else {
            Issue.record("Unexpected proposal kind")
            return
        }
        #expect(key == run)
        // Validation must see both conflicting entries, including the omission.
        #expect(assignments.count == 2)
    }

    @Test func bindingsDistinguishResourcesAndEffects() throws {
        let target = Target(run: run, id: UUID(), purpose: .handoff)
        let other = Target(run: run, id: target.id, purpose: .preferenceExport)
        #expect(target != other)
        #expect(OutputBinding(target: target, sha256: Data(), byteCount: 3, recipeVersion: nil) == nil)
        let binding = try #require(OutputBinding(target: target, sha256: Data(repeating: 1, count: 32),
                                                 byteCount: 3, recipeVersion: nil))
        let stage = Stage(output: binding, id: UUID())
        let receipt = Receipt(output: binding, id: stage.id)
        #expect(Effect.stage(binding) != .publish(stage))
        #expect(Effect.publish(stage) != .reveal(receipt))
        #expect(Effect.publish(stage) != .publish(Stage(output: binding, id: UUID())))
    }
}
