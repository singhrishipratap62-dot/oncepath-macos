import Foundation
import Synchronization

/// One frozen preview per fence. Give the writer this Gate, never the bare
/// fence. The driver closes the fence before changing review or session state.
final class Approval: Gate {
    struct ReviewState: Sendable, Equatable {
        let scope: Scope
        let revision: Revision
        let evidence: [EvidenceRef]
        let recipeVersion: Revision?
    }

    /// Independently maintained by the driver, including the expected output
    /// or the exact Stage returned by a successful prepare.
    struct Current: Sendable {
        let policy: Policy.Context
        let evidence: [EvidenceRef]
    }

    private enum Phase {
        case preview
        case staging(UUID)
        case admitted
        case publishing(UUID)
        case closed
    }

    private struct State {
        var phase = Phase.preview
        var last: UInt64
        var deadline: UInt64?
    }

    let preview: Preview
    let output: OutputBinding
    private let review: ReviewState
    private let fence: Fence
    private let current: @Sendable () -> Current?
    private let nowMs: @Sendable () -> UInt64
    private let state: Mutex<State>

    /// Inject the trusted SHA-256 service and RunClock.nowMs. Snapshot and
    /// clock reads must be bounded, synchronous and non-reentrant.
    init(review: ReviewState, bytes: Data, purpose: Target.Purpose, fence: Fence,
         sha256: (Data) throws(Reason) -> Data,
         nowMs: @escaping @Sendable () -> UInt64,
         current: @escaping @Sendable () -> Current?) throws(Reason) {
        let scope = review.scope
        guard !bytes.isEmpty, scope.source == .files, scope.mode != .teach,
              scope.mode != .replay || review.recipeVersion != nil,
              purpose != .handoff || (1...6).contains(review.evidence.count),
              review.evidence.allSatisfy({ $0.run == scope.run }),
              Set(review.evidence).count == review.evidence.count else { throw .invalid }

        let target = Target(run: scope.run, id: UUID(), purpose: purpose)
        let frozen = bytes.withUnsafeBytes { Data($0) }
        guard let binding = OutputBinding(target: target, sha256: try sha256(frozen),
                                          byteCount: UInt64(frozen.count),
                                          recipeVersion: review.recipeVersion) else { throw .invalid }
        guard fence.isCurrent(scope, revision: review.revision) else { throw .stale }
        preview = Preview(id: UUID(), revision: review.revision, target: target, bytes: frozen)
        output = binding
        self.review = review
        self.fence = fence
        self.current = current
        self.nowMs = nowMs
        state = Mutex(State(last: nowMs()))
    }

    /// Any failed transition retires this approval, including a pending
    /// grant. Cancel children only after releasing the transition lock.
    private func transition<T: Sendable>(_ body: (inout State) throws(Reason) -> T)
        throws(Reason) -> T
    {
        let result: Result<T, Reason> = state.withLock { state in
            do throws(Reason) {
                return .success(try body(&state))
            } catch {
                state.phase = .closed
                return .failure(error)
            }
        }
        if case .failure(let reason) = result { invalidate(reason: reason) }
        return try result.get()
    }

    private func validate(_ effect: Effect, _ state: inout State) throws(Reason) -> UInt64 {
        guard let snapshot = current(), snapshot.evidence == review.evidence else { throw .stale }
        let policy = Policy(current: { snapshot.policy })
        switch policy.assess(effect, review.scope, review.revision) {
        case .deny(let reason): throw reason
        case .permitted: throw .denied
        case .needsReview: break
        }
        let now = nowMs()
        guard now >= state.last, let deadline = state.deadline, now < deadline else { throw .expired }
        state.last = now
        return now
    }

    func approve(_ command: Command) throws(Reason) -> Ticket {
        try transition { state throws(Reason) in
            guard case .preview = state.phase,
                  case .approve(let run, let revision, let id) = command,
                  run == review.scope.run, revision == review.revision,
                  id == preview.id else { throw .stale }
            let start = nowMs()
            let (deadline, overflow) = start.addingReportingOverflow(30_000)
            guard start >= state.last, !overflow else { throw .expired }
            state.last = start
            state.deadline = deadline
            let effect = Effect.stage(output)
            _ = try validate(effect, &state)
            let ticket = try fence.issue(scope: review.scope, revision: revision,
                                         effect: effect, expiresAtMs: deadline)
            state.phase = .staging(ticket.nonce)
            return ticket
        }
    }

    func publication(for stage: Stage) throws(Reason) -> Ticket {
        try transition { state throws(Reason) in
            guard case .admitted = state.phase, let deadline = state.deadline else { throw .stale }
            guard stage.output == output else { throw .mismatch }
            let effect = Effect.publish(stage)
            _ = try validate(effect, &state)
            let ticket = try fence.issue(scope: review.scope, revision: review.revision,
                                         effect: effect, expiresAtMs: deadline)
            state.phase = .publishing(ticket.nonce)
            return ticket
        }
    }

    func admit(_ ticket: Ticket, now: UInt64, effectID: Effect) throws(Reason) {
        try transition { state throws(Reason) in
            let next: Phase
            switch state.phase {
            case .staging(ticket.nonce): next = .admitted
            case .publishing(ticket.nonce): next = .closed
            default: throw .stale
            }
            guard now >= state.last else { throw .expired }
            let sampled = try validate(effectID, &state)
            guard now <= sampled else { throw .expired }
            try fence.admit(ticket, now: sampled, effectID: effectID)
            state.phase = next
        }
    }

    func invalidate(reason: Reason) {
        fence.invalidate(reason: reason)
    }
}
