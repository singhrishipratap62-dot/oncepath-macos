extension Policy {
    enum Capability: Sendable, Hashable {
        case selectFiles, recognize, propose, write, reveal, saveWorkflow, setPreference, forget
    }

    /// Supplied by trusted run state, never derived from the incoming request.
    /// The expected effect pins the exact current resource, including nested output bindings.
    struct Context: Sendable {
        let scope: Scope
        let revision: Revision
        let expected: Effect
        let available: Set<Capability>
        let allowed: Set<Capability>

        init(scope: Scope, revision: Revision, expected: Effect,
             available: Set<Capability> = [], allowed: Set<Capability> = []) {
            self.scope = scope
            self.revision = revision
            self.expected = expected
            self.available = available
            self.allowed = allowed
        }
    }

    /// Read a coherent snapshot on each assessment so a revocation applies after preview.
    /// Review eligibility never authorizes dispatch. Admission must recheck the active state.
    init(current: @escaping @Sendable () -> Context?) {
        self.init(assess: { effect, scope, revision in
            guard let context = current(), context.scope == scope,
                  context.revision == revision else { return .deny(.stale) }
            guard scope.source == .files else { return .deny(.unsupported) }
            guard effect == context.expected else { return .deny(.mismatch) }
            guard let capability = Self.required(for: effect, in: scope),
                  context.allowed.contains(capability) else { return .deny(.denied) }
            guard context.available.contains(capability) else { return .deny(.unavailable) }
            return .needsReview(ReviewSummary(scope: scope, revision: revision, effect: effect))
        })
    }

    /// An unrecognized action has no typed effect. Never substitute a known operation.
    func assessRequest(_ effect: Effect?, scope: Scope, revision: Revision) -> Decision {
        guard let effect else { return .deny(.unsupported) }
        return assess(effect, scope, revision)
    }

    private static func required(for effect: Effect, in scope: Scope) -> Capability? {
        let canModify = scope.mode == .doIt || scope.mode == .replay
        switch effect {
        case .select(let kind):
            return kind == .files ? .selectFiles : nil
        case .recognize(let ref):
            return ref.run == scope.run ? .recognize : nil
        case .propose:
            return .propose
        case .stage(let output):
            return canModify && output.target.run == scope.run ? .write : nil
        case .publish(let stage):
            return canModify && stage.output.target.run == scope.run ? .write : nil
        case .reveal(let receipt):
            return canModify && receipt.output.target.run == scope.run ? .reveal : nil
        case .saveWorkflow:
            return canModify ? .saveWorkflow : nil
        case .setPreference:
            return canModify ? .setPreference : nil
        case .forget(let memory):
            switch memory {
            case .project(let project), .preference(let project), .recipe(let project, _):
                return canModify && project == scope.projectID ? .forget : nil
            }
        }
    }
}
