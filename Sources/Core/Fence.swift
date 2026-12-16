import Foundation
import Synchronization

/// One coordinator-owned generation. Never reopen a stopped fence. Invalidate
/// before replacing it on edits, session changes or a fresh run.
final class Fence: Gate {
    private struct State {
        var epoch: UInt64?
        var closed: Reason?
        var pending: Ticket?
        var children: [UUID: Task<Void, Never>] = [:]
    }

    private let sessionID = UUID()
    private let scope: Scope
    private let revision: Revision
    private let state: Mutex<State>

    init(scope: Scope, revision: Revision) {
        self.scope = scope
        self.revision = revision
        state = Mutex(State(epoch: scope.run.epoch))
    }

    /// A callback must carry its original fence. This snapshot never permits
    /// dispatch. Recheck after suspension and use admit at the actual call.
    func isCurrent(_ scope: Scope, revision: Revision) -> Bool {
        state.withLock {
            $0.closed == nil && $0.epoch == scope.run.epoch && self.scope == scope
                && self.revision == revision && !Task.isCancelled
        }
    }

    /// Only Core's issuer calls this after policy and any required consent.
    /// Serialized effects have one outstanding slot. A second request cannot
    /// replace an outstanding grant or extend its deadline.
    func issue(scope: Scope, revision: Revision, effect: Effect, expiresAtMs: UInt64)
        throws(Reason) -> Ticket
    {
        guard self.scope == scope, self.revision == revision else { throw .stale }
        guard scope.source == .files, belongsToScope(effect) else { throw .denied }
        let ticket = Ticket(sessionID: sessionID, scope: scope, revision: revision,
                            effect: effect, expiresAtMs: expiresAtMs, nonce: UUID())
        let failure: Reason? = state.withLock { state in
            if let reason = state.closed { return reason }
            guard !Task.isCancelled else { return .interrupted }
            guard state.pending == nil else { return .denied }
            state.pending = ticket
            return nil
        }
        if let failure { throw failure }
        return ticket
    }

    private func belongsToScope(_ effect: Effect) -> Bool {
        switch effect {
        case .select(let kind): kind == scope.source
        case .recognize(let ref): ref.run == scope.run
        case .propose: true
        case .stage(let output): scope.mode != .teach && output.target.run == scope.run
        case .publish(let stage): scope.mode != .teach && stage.output.target.run == scope.run
        case .reveal(let receipt): scope.mode != .teach && receipt.output.target.run == scope.run
        case .saveWorkflow, .setPreference: scope.mode != .teach
        case .forget(.project(let id)), .forget(.preference(let id)), .forget(.recipe(let id, _)):
            scope.mode != .teach && id == scope.projectID
        }
    }

    /// Supply monotonic milliseconds at dispatch. On success call the OS
    /// immediately, without a queue hop. Stop cannot roll back that admission.
    func admit(_ ticket: Ticket, now: UInt64, effectID: Effect) throws(Reason) {
        let failure: Reason? = state.withLock { state in
            if let reason = state.closed { return reason }
            guard let grant = state.pending, grant.nonce == ticket.nonce,
                  ticket.sessionID == sessionID, ticket.scope == scope,
                  ticket.scope.run.epoch == state.epoch, ticket.revision == revision
            else { return .stale }

            // Burn even a failed matching attempt. Effect comparisons have
            // fixed-size fields, including the validated 32-byte digest.
            state.pending = nil
            guard !Task.isCancelled else { return .interrupted }
            guard ticket.expiresAtMs == grant.expiresAtMs, now < grant.expiresAtMs
            else { return .expired }
            guard ticket.effect == grant.effect, effectID == grant.effect else { return .mismatch }
            return nil
        }
        if let failure { throw failure }
    }

    /// Children still need admission even if they start before registration.
    /// Remove completed tasks with finishChild. Never cancel under the lock:
    /// cancellation handlers can synchronously re-enter the fence.
    func register(_ child: Task<Void, Never>) -> UUID? {
        let id = UUID()
        let accepted = state.withLock { state in
            guard state.closed == nil, state.children.count < 32,
                  state.children[id] == nil else { return false }
            state.children[id] = child
            return true
        }
        if !accepted { child.cancel() }
        return accepted ? id : nil
    }

    func finishChild(_ id: UUID) {
        _ = state.withLock { $0.children.removeValue(forKey: id) }
    }

    func invalidate(reason: Reason) {
        // Move the entire retired state out so even final releases of
        // externally backed digest storage occur after unlocking.
        let retired = state.withLock { state -> State? in
            guard state.closed == nil else { return nil }
            let previous = state
            let next = scope.run.epoch == .max ? nil : scope.run.epoch + 1
            state = State(epoch: next, closed: reason)
            return previous
        }
        guard let retired else { return }
        for child in retired.children.values { child.cancel() }
    }
}
