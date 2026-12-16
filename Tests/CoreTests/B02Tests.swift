@testable import Core
import Foundation
import Testing

struct B02Tests {
    private let scope = Scope(run: RunKey(id: UUID(), epoch: 7), projectID: UUID(),
                              mode: .doIt, source: .files)
    private let revision = Revision(rawValue: 2)

    private func grant(_ fence: Fence, _ effect: Effect = .propose) throws -> Ticket {
        try fence.issue(scope: scope, revision: revision, effect: effect, expiresAtMs: 100)
    }

    @Test func oneSlotAndExactBindings() throws {
        let fence = Fence(scope: scope, revision: revision)
        let other = Fence(scope: scope, revision: revision)
        let ticket = try grant(fence)
        let foreign = try grant(other)
        #expect(throws: Reason.denied) { try grant(fence) }
        #expect(throws: Reason.stale) { try fence.admit(foreign, now: 1, effectID: .propose) }
        try fence.admit(ticket, now: 99, effectID: .propose)
        let next = try grant(fence)
        #expect(throws: Reason.stale) { try fence.admit(ticket, now: 99, effectID: .propose) }
        #expect(throws: Reason.expired) { try fence.admit(next, now: 100, effectID: .propose) }
        #expect(throws: Reason.stale) { try fence.admit(next, now: 99, effectID: .propose) }
        let wrong = Scope(run: scope.run, projectID: UUID(), mode: .doIt, source: .files)
        #expect(!fence.isCurrent(wrong, revision: revision))
        #expect(throws: Reason.stale) {
            try fence.issue(scope: wrong, revision: revision, effect: .propose, expiresAtMs: 100)
        }
        #expect(throws: Reason.stale) {
            try fence.issue(scope: scope, revision: Revision(rawValue: 3),
                            effect: .propose, expiresAtMs: 100)
        }
        #expect(throws: Reason.denied) { try grant(fence, .select(.window)) }
        #expect(throws: Reason.denied) { try grant(fence, .forget(.project(UUID()))) }
    }

    @Test func substitutionsBurnGrant() throws {
        let fence = Fence(scope: scope, revision: revision)
        let target = Target(run: scope.run, id: UUID(), purpose: .handoff)
        let output = try #require(OutputBinding(target: target, sha256: Data(repeating: 1, count: 32),
                                                byteCount: 20, recipeVersion: revision))
        let stage = Stage(output: output, id: UUID())
        let ticket = try grant(fence, .publish(stage))
        let replaced = Stage(output: output, id: UUID())
        #expect(throws: Reason.mismatch) {
            try fence.admit(ticket, now: 1, effectID: .publish(replaced))
        }
        #expect(throws: Reason.stale) { try fence.admit(ticket, now: 1, effectID: .publish(stage)) }
        let fresh = try grant(fence, .stage(output))
        let forged = Ticket(sessionID: fresh.sessionID, scope: scope, revision: revision,
                            effect: .propose, expiresAtMs: 100, nonce: fresh.nonce)
        #expect(throws: Reason.mismatch) { try fence.admit(forged, now: 1, effectID: .propose) }
    }

    @Test func stopCancelsChildrenAndRejectsLateRegistration() async throws {
        let fence = Fence(scope: scope, revision: revision)
        let ticket = try grant(fence)
        let child = Task {
            await withTaskCancellationHandler {
                while !Task.isCancelled { await Task.yield() }
            } onCancel: {
                #expect(!fence.isCurrent(scope, revision: revision))
                fence.invalidate(reason: .stale)
            }
            #expect(throws: Reason.interrupted) {
                try fence.admit(ticket, now: 1, effectID: .propose)
            }
        }
        let id = try #require(fence.register(child))
        fence.invalidate(reason: .interrupted)
        #expect(child.isCancelled)
        await child.value
        fence.finishChild(id)
        let late = Task { while !Task.isCancelled { await Task.yield() } }
        #expect(fence.register(late) == nil)
        #expect(late.isCancelled)
        await late.value
        #expect(throws: Reason.interrupted) { try grant(fence) }
    }

    @Test func boundedRegistrationAndTerminalEpoch() throws {
        let last = Scope(run: RunKey(id: scope.run.id, epoch: .max), projectID: scope.projectID,
                         mode: .doIt, source: .files)
        let fence = Fence(scope: last, revision: revision)
        #expect(fence.isCurrent(last, revision: revision))
        #expect(!fence.isCurrent(scope, revision: revision))
        func sleeper() -> Task<Void, Never> {
            Task { try? await Task.sleep(for: .seconds(5)) }
        }
        let children = (0..<32).map { _ in sleeper() }
        defer { for child in children { child.cancel() } }
        let ids = try children.map { child in try #require(fence.register(child)) }
        let overflow = sleeper()
        #expect(fence.register(overflow) == nil)
        #expect(overflow.isCancelled)
        fence.finishChild(ids[0])
        fence.invalidate(reason: .interrupted)
        #expect(!children[0].isCancelled)
        #expect(children.dropFirst().allSatisfy { $0.isCancelled })
        #expect(!fence.isCurrent(last, revision: revision))
        #expect(throws: Reason.interrupted) {
            try fence.issue(scope: last, revision: revision, effect: .propose, expiresAtMs: 100)
        }
    }

    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state
        }
    }

    @Test func seededStopCallbackAndDoubleDispatch() async throws {
        enum Event: CaseIterable { case stop, callback, first, second }
        for seed in 0..<100 {
            var rng = Seeded(state: UInt64(seed))
            let order = Event.allCases.shuffled(using: &rng)
            let fence = Fence(scope: scope, revision: revision)
            let ticket = try grant(fence)
            var stopped = false
            var admitted = false
            for event in order {
                switch event {
                case .stop:
                    fence.invalidate(reason: .interrupted)
                    stopped = true
                case .callback:
                    #expect(fence.isCurrent(scope, revision: revision) == !stopped)
                case .first, .second:
                    let success = (try? fence.admit(ticket, now: 1, effectID: .propose)) != nil
                    #expect(success == (!stopped && !admitted), "seed \(seed)")
                    admitted = admitted || success
                }
            }

            // Also contend on a fresh instance. A dispatch overlapping Stop
            // may win, but one started after observing closure never can.
            let race = Fence(scope: scope, revision: revision)
            let grant = try grant(race)
            let wins = await withTaskGroup(of: Int.self) { group in
                for event in order {
                    let delay = Int.random(in: 0...5, using: &rng)
                    group.addTask {
                        for _ in 0..<delay { await Task.yield() }
                        if event == .stop {
                            race.invalidate(reason: .interrupted)
                            return 0
                        }
                        let current = race.isCurrent(scope, revision: revision)
                        if event == .callback { await Task.yield() }
                        guard (try? race.admit(grant, now: 1, effectID: .propose)) != nil
                        else { return 0 }
                        #expect(current, "seed \(seed)")
                        return 1
                    }
                }
                return await group.reduce(0, +)
            }
            #expect(wins <= 1)
            #expect(!race.isCurrent(scope, revision: revision))
            #expect(throws: Reason.interrupted) { try race.admit(grant, now: 1, effectID: .propose) }
        }
    }
}
