@testable import Core
import Foundation
import Synchronization
import Testing

struct B01Tests {
    private let run = RunKey(id: UUID(), epoch: 4)
    private let project = UUID()
    private let revision = Revision(rawValue: 2)
    private typealias Capability = Policy.Capability
    private let all: Set<Capability> = [
        .selectFiles, .recognize, .propose, .write, .reveal, .saveWorkflow, .setPreference, .forget
    ]

    private func scope(_ mode: Mode = .doIt, source: InputKind = .files) -> Scope {
        Scope(run: run, projectID: project, mode: mode, source: source)
    }

    private func output(_ key: RunKey, target: UUID = UUID(), digest: UInt8 = 1,
                        count: UInt64 = 12, version: Revision? = nil) throws -> OutputBinding {
        try #require(OutputBinding(target: Target(run: key, id: target, purpose: .handoff),
                                   sha256: Data(repeating: digest, count: 32),
                                   byteCount: count, recipeVersion: version))
    }

    private func policy(_ effect: Effect, in scope: Scope,
                        available: Set<Capability>? = nil, allowed: Set<Capability>? = nil) -> Policy {
        let snapshot = Policy.Context(scope: scope, revision: revision, expected: effect,
                                      available: available ?? all, allowed: allowed ?? all)
        return Policy(current: { snapshot })
    }

    private func denied(_ decision: Decision, _ reason: Reason) {
        guard case .deny(let actual) = decision else {
            Issue.record("Expected denial")
            return
        }
        #expect(actual == reason)
    }

    private func review(_ decision: Decision, _ effect: Effect, _ scope: Scope) {
        guard case .needsReview(let summary) = decision else {
            Issue.record("Expected native review only")
            return
        }
        #expect(summary.scope == scope)
        #expect(summary.revision == revision)
        #expect(summary.effect == effect)
    }

    @Test func intersectionAndTeachRestrictions() throws {
        let binding = try output(run)
        let cases: [(Effect, Capability, Bool)] = [
            (.select(.files), .selectFiles, true),
            (.recognize(EvidenceRef(run: run, id: UUID())), .recognize, true),
            (.propose, .propose, true),
            (.stage(binding), .write, false),
            (.publish(Stage(output: binding, id: UUID())), .write, false),
            (.reveal(Receipt(output: binding, id: UUID())), .reveal, false),
            (.saveWorkflow, .saveWorkflow, false), (.setPreference, .setPreference, false),
            (.forget(.project(project)), .forget, false),
            (.forget(.preference(project: project)), .forget, false),
            (.forget(.recipe(project: project, id: UUID())), .forget, false)
        ]
        for (effect, capability, teachAllowed) in cases {
            for mode in [Mode.teach, .doIt, .replay] {
                let active = scope(mode)
                let decision = policy(effect, in: active, available: [capability], allowed: [capability])
                    .assess(effect, active, revision)
                if mode == .teach && !teachAllowed {
                    denied(decision, .denied)
                } else {
                    review(decision, effect, active)
                    denied(policy(effect, in: active, available: all.subtracting([capability]))
                        .assess(effect, active, revision), .unavailable)
                }
                denied(policy(effect, in: active, allowed: all.subtracting([capability]))
                    .assess(effect, active, revision), .denied)
            }
        }
    }

    @Test func unknownDisabledOrMissingContext() {
        let active = scope()
        let absent = Policy(current: { nil })
        denied(absent.assess(.propose, active, revision), .stale)
        let empty = Policy.Context(scope: active, revision: revision, expected: .propose)
        denied(Policy(current: { empty }).assess(.propose, active, revision), .denied)
        let files = policy(.select(.files), in: active)
        denied(files.assessRequest(nil, scope: active, revision: revision), .unsupported)
        denied(files.assess(.propose, active, revision), .mismatch)
        denied(policy(.select(.window), in: active).assess(.select(.window), active, revision), .denied)
        let window = scope(source: .window)
        denied(policy(.select(.window), in: window).assess(.select(.window), window, revision), .unsupported)
    }

    @Test func rejectStaleScopeAndResourcesEvenIfListed() throws {
        let active = scope()
        let old = RunKey(id: run.id, epoch: run.epoch - 1)
        let check = policy(.propose, in: active)
        for other in [scope(.teach), scope(.replay), scope(source: .window),
                      Scope(run: old, projectID: project, mode: .doIt, source: .files),
                      Scope(run: run, projectID: UUID(), mode: .doIt, source: .files)] {
            denied(check.assess(.propose, other, revision), .stale)
        }
        denied(check.assess(.propose, active, Revision(rawValue: 1)), .stale)
        let foreign = try output(old)
        let invalid: [Effect] = [
            .recognize(EvidenceRef(run: old, id: UUID())), .stage(foreign),
            .publish(Stage(output: foreign, id: UUID())), .reveal(Receipt(output: foreign, id: UUID())),
            .forget(.project(UUID())), .forget(.preference(project: UUID())),
            .forget(.recipe(project: UUID(), id: UUID()))
        ]
        for effect in invalid {
            denied(policy(effect, in: active).assess(effect, active, revision), .denied)
        }
    }

    @Test func exactBindingAndRevocationAfterPreview() throws {
        let active = scope()
        let binding = try output(run)
        let id = binding.target.id
        let expected = Effect.stage(binding)
        let state = Mutex(Policy.Context(scope: active, revision: revision, expected: expected,
                                         available: all, allowed: all))
        let check = Policy(current: { state.withLock { $0 } })
        review(check.assess(expected, active, revision), expected, active)
        for changed in try [output(run), output(run, target: id, digest: 2),
                            output(run, target: id, count: 13), output(run, target: id, version: revision)] {
            denied(check.assess(.stage(changed), active, revision), .mismatch)
        }
        let stage = Effect.publish(Stage(output: binding, id: UUID()))
        denied(policy(stage, in: active).assess(.publish(Stage(output: binding, id: UUID())),
                                               active, revision), .mismatch)
        let receipt = Effect.reveal(Receipt(output: binding, id: UUID()))
        denied(policy(receipt, in: active).assess(.reveal(Receipt(output: binding, id: UUID())),
                                                 active, revision), .mismatch)
        state.withLock {
            $0 = Policy.Context(scope: active, revision: revision, expected: expected,
                                available: all, allowed: all.subtracting([.write]))
        }
        denied(check.assess(expected, active, revision), .denied)
    }
}
