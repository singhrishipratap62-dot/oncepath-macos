import Foundation
import Testing
import TestSupport
@testable import Core

/// Runs a typed-throwing call and reports the result. Closures that convert typed throws
/// to untyped throws crash the Swift 6.4 code generator, so the tests avoid that conversion.
private func settle<T: Sendable>(_ body: () async throws(Reason) -> T) async -> Result<T, Reason> {
    do throws(Reason) {
        return .success(try await body())
    } catch {
        return .failure(error)
    }
}

private func settlePlanner<T: Sendable>(_ body: () async throws(PlannerError) -> T) async -> Result<T, PlannerError> {
    do throws(PlannerError) {
        return .success(try await body())
    } catch {
        return .failure(error)
    }
}

private func refusal(_ body: () throws(Reason) -> Void) -> Reason? {
    do throws(Reason) {
        try body()
        return nil
    } catch {
        return error
    }
}

private extension Result {
    var failureValue: Failure? {
        if case .failure(let failure) = self { return failure }
        return nil
    }
}

struct FakeTests {
    private let run = RunKey(id: IDSource.uuid(900), epoch: 1)

    private func target() -> Target {
        Target(run: run, id: IDSource.uuid(901), purpose: .handoff)
    }

    private func ticket(_ effect: Effect) -> Ticket {
        Ticket(sessionID: IDSource.uuid(902), scope: scope(), revision: Revision(rawValue: 1),
               effect: effect, expiresAtMs: 10_000, nonce: IDSource.uuid(903))
    }

    private func scope() -> Scope {
        Scope(run: run, projectID: IDSource.uuid(904), mode: .teach, source: .files)
    }

    // MARK: Manual clock

    @Test func clockMovesOnlyWhenAdvancedAndKeepsUTCSeparate() {
        let clock = ManualClock(startMs: 100, utcSeconds: 1_000)
        #expect(clock.nowMs() == 100)
        #expect(clock.nowMs() == 100)
        #expect(clock.utcSeconds() == 1_000)
        clock.advance(byMs: 2_500)
        #expect(clock.nowMs() == 2_600)
        #expect(clock.utcSeconds() == 1_002)
        clock.setUTC(seconds: 50)
        #expect(clock.nowMs() == 2_600)
        #expect(clock.utcSeconds() == 50)
        clock.advance(toMs: 10)
        #expect(clock.nowMs() == 2_600)
    }

    @Test func sleepersWakeInDeadlineOrderNotArrivalOrder() async throws {
        let clock = ManualClock()
        let late = Task { () async throws(Reason) -> UInt64 in
            try await clock.sleep(untilMs: 500)
            return clock.nowMs()
        }
        await clock.untilSleeping(1)
        let early = Task { () async throws(Reason) -> UInt64 in
            try await clock.sleep(untilMs: 200)
            return clock.nowMs()
        }
        await clock.untilSleeping(2)
        #expect(clock.pendingDeadlines == [200, 500])

        #expect(clock.advance(byMs: 199) == 0)
        #expect(clock.sleeperCount == 2)
        #expect(clock.advance(byMs: 1) == 1)
        #expect(try await early.value == 200)
        #expect(clock.pendingDeadlines == [500])
        #expect(clock.advance(byMs: 1_000) == 1)
        #expect(try await late.value == 1_200)
        #expect(clock.log.entries.map(\.name) == ["sleep", "sleep"])
    }

    @Test func sleepingUntilAPastDeadlineReturnsAtOnce() async throws {
        let clock = ManualClock(startMs: 1_000)
        try await clock.sleep(untilMs: 1_000)
        try await clock.sleep(untilMs: 5)
        #expect(clock.sleeperCount == 0)
    }

    @Test func cancellingASleeperInterruptsIt() async throws {
        let clock = ManualClock()
        let sleeper = Task { await settle { () async throws(Reason) in try await clock.sleep(untilMs: 9_999) } }
        await clock.untilSleeping(1)
        sleeper.cancel()
        let outcome = await sleeper.value
        #expect(outcome.failureValue == Reason.interrupted)
        #expect(clock.sleeperCount == 0)
    }

    // MARK: Suspended completions released out of order

    @Test func twoSuspendedCallbacksReleaseOutOfOrder() async throws {
        let log = DispatchLog()
        let planner = FakePlanner(log: log)
        let intent = PlanRequest(run: run, allowed: try #require(OrderedSections([.decision])),
                                 role: .intent(instruction: "synthetic one"))
        let classify = PlanRequest(run: run, allowed: try #require(OrderedSections([.action])),
                                   role: .classify(lines: ["synthetic two"]))
        planner.proposals.plan(.suspend(tag: "first"), .suspend(tag: "second"))

        let first = Task { await settlePlanner { () async throws(PlannerError) -> Proposal in try await planner.propose(intent) } }
        await planner.proposals.suspension.untilParked(1)
        let second = Task { await settlePlanner { () async throws(PlannerError) -> Proposal in try await planner.propose(classify) } }
        await planner.proposals.suspension.untilParked(2)
        #expect(planner.proposals.suspension.parked.map(\.tag) == ["first", "second"])

        let secondSeq = try #require(planner.proposals.suspension.parked.last?.seq)
        let firstSeq = try #require(planner.proposals.suspension.parked.first?.seq)

        // Release the later call first. The earlier call stays suspended.
        let grouping: Grouping? = .source
        let intentResult = Proposal.intent(run: run, sections: try #require(OrderedSections([.action])),
                                           grouping: grouping)
        #expect(planner.proposals.suspension.resume(seq: secondSeq, returning: .success(intentResult)))
        let secondValue = try await second.value.get()
        guard case .intent(_, let sections, let got) = secondValue else {
            Issue.record("Expected the planned intent proposal.")
            return
        }
        #expect(sections.values == [.action])
        #expect(got == .source)
        #expect(planner.proposals.suspension.parkedCount == 1)

        // Now fail the earlier call.
        #expect(planner.proposals.suspension.resume(seq: firstSeq, returning: .failure(.timedOut)))
        let firstOutcome = await first.value
        #expect(firstOutcome.failureValue == PlannerError.timedOut)

        #expect(planner.proposals.suspension.releasedOrder == [secondSeq, firstSeq])
        #expect(log.names == ["propose", "propose"])
        // Releasing again is a no-op.
        #expect(!planner.proposals.suspension.resume(seq: firstSeq, returning: .failure(.refused)))
    }

    @Test func suspendedCallsCanBeReleasedByTag() async throws {
        let writer = FakeWriter()
        writer.verifications.plan(.suspend(tag: "a"), .suspend(tag: "b"))
        let output = try #require(OutputBinding(target: target(), sha256: Data(count: 32),
                                                byteCount: 0, recipeVersion: nil))
        let receipt = Receipt(output: output, id: IDSource.uuid(905))
        let a = Task { await settle { () async throws(Reason) -> Verification in try await writer.verify(receipt) } }
        await writer.verifications.suspension.untilParked(1)
        let b = Task { await settle { () async throws(Reason) -> Verification in try await writer.verify(receipt) } }
        await writer.verifications.suspension.untilParked(2)

        #expect(writer.verifications.suspension.resume(tag: "b", returning: .failure(.io)))
        let bOutcome = await b.value
        #expect(bOutcome.failureValue == Reason.io)
        #expect(writer.verifications.suspension.resume(tag: "a", returning: .success(.unverified(.expired))))
        guard case .unverified(let reason) = try await a.value.get() else {
            Issue.record("Expected an unverified result.")
            return
        }
        #expect(reason == .expired)
        #expect(!writer.verifications.suspension.resume(tag: "a", returning: .failure(.io)))
    }

    // MARK: Planned outcomes

    @Test func plannedOutcomesAreConsumedInOrderThenDefaultsApply() async throws {
        let input = FakeInput()
        let ref = input.evidence.add(run: run, lines: ["x"])
        input.selections.plan(.fail(.denied), .succeed([]))
        let r4971 = await settle { () async throws(Reason) in _ = try await input.select(kind: .files, run: run) }
        #expect(r4971.failureValue == Reason.denied)
        #expect(try await input.select(kind: .files, run: run).isEmpty)
        #expect(input.selections.plannedCount == 0)
        #expect(try await input.select(kind: .files, run: run) == [ref])
        let other = RunKey(id: IDSource.uuid(906), epoch: 1)
        let r1863 = await settle { () async throws(Reason) in _ = try await input.select(kind: .window, run: other) }
        #expect(r1863.failureValue == Reason.unavailable)
    }

    @Test func plannerIsUnavailableUnlessPlanned() async throws {
        let fresh = FakePlanner()
        guard case .unavailable(let first) = fresh.capabilities() else {
            Issue.record("A new planner must report unavailable.")
            return
        }
        #expect(first == .unavailable)
        let planner = FakePlanner(availability: .unavailable(.unsupportedLocale))
        guard case .unavailable(let why) = planner.capabilities() else {
            Issue.record("Expected unavailable.")
            return
        }
        #expect(why == .unsupportedLocale)
        planner.setAvailability(.available)
        guard case .available = planner.capabilities() else {
            Issue.record("Expected available.")
            return
        }
        let request = PlanRequest(run: run, allowed: try #require(OrderedSections([.all])),
                                  role: .intent(instruction: "synthetic"))
        let r6621 = await settlePlanner { () async throws(PlannerError) in _ = try await planner.propose(request) }
        #expect(r6621.failureValue == PlannerError.unavailable)
    }

    // MARK: Memory-only evidence

    @Test func evidenceAndOCRStayInMemoryAndDisposalMakesReferencesStale() async throws {
        let log = DispatchLog()
        let input = FakeInput(log: log)
        let ocr = FakeOCR(evidence: input.evidence, log: log)
        let ref = input.evidence.add(run: run, lines: ["Decision: ship", "Action: test"])
        let selected = try await input.select(kind: .files, run: run)
        #expect(selected == [ref])
        let lines = try await ocr.recognize(ref)
        #expect(lines.map(\.literal) == ["Decision: ship", "Action: test"])
        #expect(lines.map(\.id.ordinal) == [0, 1])

        await input.dispose(run: run)
        #expect(input.evidence.count == 0)
        let r5173 = await settle { () async throws(Reason) in _ = try await ocr.recognize(ref) }
        #expect(r5173.failureValue == Reason.stale)
        #expect(log.names == ["select", "recognize", "dispose", "recognize"])
    }

    @Test func idsAreDeterministic() {
        let a = IDSource(namespace: 5)
        let b = IDSource(namespace: 5)
        #expect(a.next() == b.next())
        #expect(a.next() == b.next())
        #expect(a.next() != IDSource(namespace: 6).next())
    }

    // MARK: Gate

    @Test func gateDeniesByDefaultFollowsPlanAndStopsAfterInvalidation() throws {
        let gate = FakeGate()
        let effect = Effect.propose
        #expect(refusal { () throws(Reason) in try gate.admit(ticket(effect), now: 5, effectID: effect) } == Reason.denied)
        gate.plan(.permit, .deny(.expired))
        try gate.admit(ticket(effect), now: 6, effectID: effect)
        #expect(refusal { () throws(Reason) in try gate.admit(ticket(effect), now: 7, effectID: effect) } == Reason.expired)
        gate.plan(.permit)
        gate.invalidate(reason: .interrupted)
        gate.invalidate(reason: .budget)
        #expect(gate.invalidation == .interrupted)
        #expect(refusal { () throws(Reason) in try gate.admit(ticket(effect), now: 8, effectID: effect) } == Reason.interrupted)
        #expect(gate.log.names == ["admit", "admit", "admit", "invalidate", "invalidate", "admit"])
        guard case .admit(let recorded, let now) = gate.log.entries[1] else {
            Issue.record("Expected an admit record.")
            return
        }
        #expect(recorded == effect)
        #expect(now == 6)
    }

    // MARK: Writer and revealer

    @Test func writerStagesPublishesAndVerifiesInMemory() async throws {
        let writer = FakeWriter()
        let bytes = Data("synthetic body".utf8)
        let t = target()
        let stage = try await writer.prepare(bytes: bytes, target: t, stageGrant: ticket(.stage(
            try #require(OutputBinding(target: t, sha256: Data(count: 32), byteCount: 0, recipeVersion: nil)))))
        #expect(stage.output.byteCount == UInt64(bytes.count))
        #expect(stage.output.sha256.count == 32)
        #expect(writer.publishedCount == 0)

        let receipt = try await writer.publish(stage, ticket: ticket(.publish(stage)))
        #expect(writer.publishedBytes(for: receipt) == bytes)
        let r7381 = await settle { () async throws(Reason) in _ = try await writer.publish(stage, ticket: ticket(.publish(stage))) }
        #expect(r7381.failureValue == Reason.stale)

        guard case .verified(let verified) = try await writer.verify(receipt) else {
            Issue.record("Expected verification.")
            return
        }
        #expect(verified == receipt)

        writer.tamper(receipt, bytes: Data("other body".utf8))
        guard case .unverified(let reason) = try await writer.verify(receipt) else {
            Issue.record("Expected a mismatch.")
            return
        }
        #expect(reason == .mismatch)
        #expect(writer.log.names == ["prepare", "publish", "publish", "verify", "verify"])
    }

    @Test func revealerRecordsAndHonorsPlannedFailure() async throws {
        let revealer = FakeRevealer()
        let output = try #require(OutputBinding(target: target(), sha256: Data(count: 32),
                                                byteCount: 1, recipeVersion: nil))
        let receipt = Receipt(output: output, id: IDSource.uuid(907))
        let t = ticket(.reveal(receipt))
        try await revealer.reveal(receipt, ticket: t)
        revealer.outcomes.plan(.fail(.mismatch))
        let r3393 = await settle { () async throws(Reason) in _ = try await revealer.reveal(receipt, ticket: t) }
        #expect(r3393.failureValue == Reason.mismatch)
        #expect(revealer.log.names == ["reveal", "reveal"])
    }

    // MARK: Driver and store

    @Test func driverReturnsPlannedProjectionsAndDeniesUnplannedCommands() async throws {
        let driver = FakeDriver(fallbackRun: run)
        let denied = await driver.handle(.stop)
        #expect(denied.event.reason == .denied)
        #expect(denied.event.kind == .failed)
        let other = RunKey(id: IDSource.uuid(908), epoch: 2)
        let scoped = await driver.handle(.cancelPicker(other))
        #expect(scoped.event.run == other.id)
        #expect(scoped.event.epoch == 2)

        let planned = Projection(event: Event(run: run, seq: 1, elapsedMs: 0, kind: .state, stage: .begin))
        driver.responses.plan(.succeed(planned))
        let got = await driver.handle(.begin(project: IDSource.uuid(909), task: .teach(instruction: "synthetic")))
        #expect(got.event.seq == 1)
        #expect(driver.log.names == ["handle", "handle", "handle"])
    }

    @Test func driverEventsReachOnlySubscribersOfTheRun() async throws {
        let driver = FakeDriver(fallbackRun: run)
        let stream = driver.events(run: run)
        let elsewhere = driver.events(run: RunKey(id: IDSource.uuid(910), epoch: 1))
        driver.emit(Event(run: run, seq: 1, elapsedMs: 0, kind: .state, stage: .begin))
        driver.emit(Event(run: run, seq: 2, elapsedMs: 5, kind: .closed, stage: .stopped, reason: .interrupted))
        driver.finishEvents(run: run)
        var seen: [UInt64] = []
        for await event in stream { seen.append(event.seq) }
        #expect(seen == [1, 2])
        _ = elsewhere
    }

    @Test func storeEnforcesVersionsAndRecordsCalls() async throws {
        let store = FakeStore()
        let project = IDSource.uuid(911)
        let probe1 = await settle { () async throws(Reason) in _ = try await store.snapshot(project: project) }
        #expect(probe1.failureValue == Reason.unavailable)
        await store.seed(Snapshot(project: project, version: Revision(rawValue: 3), grouping: nil,
                                  observationEnabled: true))
        let stale = await settle { () async throws(Reason) in
            _ = try await store.transact(.preference(project: project, grouping: .source),
                                         expectedVersion: Revision(rawValue: 2))
        }
        #expect(stale.failureValue == Reason.stale)
        let updated = try await store.transact(.preference(project: project, grouping: .source),
                                               expectedVersion: Revision(rawValue: 3))
        #expect(updated.version.rawValue == 4)
        #expect(updated.grouping == .source)
        #expect(try await store.export(.preference(project: project)) == .source)

        let recipe = RecipeV1(sections: try #require(OrderedSections([.decision, .action])), grouping: .section)
        let choices = Choices(title: "Synthetic", category: .project, grouping: .section)
        _ = try await store.transact(.save(project: project, recipe: recipe, choices: choices),
                                     expectedVersion: updated.version)
        let saved = await store.savedRecipes(project: project)
        #expect(saved.map(\.recipe) == [recipe])
        try await store.forget(.recipe(project: project, id: try #require(saved.first?.id)))
        #expect(await store.savedRecipes(project: project).isEmpty)

        await store.failNext(.io)
        let probe2 = await settle { () async throws(Reason) in _ = try await store.snapshot(project: project) }
        #expect(probe2.failureValue == Reason.io)
        #expect(try await store.snapshot(project: project).project == project)
        try await store.forget(.project(project))
        let probe3 = await settle { () async throws(Reason) in _ = try await store.snapshot(project: project) }
        #expect(probe3.failureValue == Reason.unavailable)
    }

    // MARK: Zero OS effects

    @Test func fullScriptedFlowRecordsOnlyDispatchesAndLeavesCheckoutUnchanged() async throws {
        // The shared temporary directory is not compared: other processes write to it.
        let fm = FileManager.default
        func listing() -> [String] {
            ((try? fm.contentsOfDirectory(atPath: fm.currentDirectoryPath)) ?? []).sorted()
        }
        let before = listing()

        let log = DispatchLog()
        let clock = ManualClock(log: log)
        let input = FakeInput(log: log)
        let ocr = FakeOCR(evidence: input.evidence, log: log)
        let writer = FakeWriter(log: log)
        let revealer = FakeRevealer(log: log)
        let ref = input.evidence.add(run: run, lines: ["Decision: synthetic"])
        _ = try await input.select(kind: .files, run: run)
        _ = try await ocr.recognize(ref)
        let t = target()
        let binding = try #require(OutputBinding(target: t, sha256: Data(count: 32), byteCount: 0,
                                                 recipeVersion: nil))
        let stage = try await writer.prepare(bytes: Data("body".utf8), target: t,
                                             stageGrant: ticket(.stage(binding)))
        let receipt = try await writer.publish(stage, ticket: ticket(.publish(stage)))
        _ = try await writer.verify(receipt)
        try await revealer.reveal(receipt, ticket: ticket(.reveal(receipt)))
        let sleeper = Task { await settle { () async throws(Reason) in try await clock.sleep(untilMs: 10) } }
        await clock.untilSleeping(1)
        clock.advance(byMs: 10)
        #expect(await sleeper.value.failureValue == nil)
        await input.dispose(run: run)

        #expect(log.names == ["select", "recognize", "prepare", "publish", "verify", "reveal", "sleep", "dispose"])
        #expect(listing() == before)
    }

    @Test func doublesImportOnlyPortableFrameworksAndUseNoSystemEffects() throws {
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Support/Fakes.swift")
        let text = try String(contentsOf: source, encoding: .utf8)
        let imports = text.split(separator: "\n").filter { $0.hasPrefix("import ") }.map(String.init)
        #expect(imports == ["import Core", "import Foundation", "import Synchronization"])
        let forbidden = [
            "URLSession", "FileManager", "FileHandle", "Process(", "NSWorkspace", "NSPasteboard",
            "UserDefaults", "Keychain", "Task.sleep", "ContinuousClock", "DispatchQueue",
            "Date()", "ProcessInfo", "NSAppleScript", "CGWindow", "Socket", "write(to"
        ]
        for token in forbidden {
            #expect(!text.contains(token), "Fakes.swift must not use \(token).")
        }
    }
}
