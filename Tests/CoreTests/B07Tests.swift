@testable import Core
import CryptoKit
import Foundation
import Synchronization
import Testing

struct B07Tests {
    private final class Fixture: Sendable {
        let approval: Approval
        let scope: Scope
        let revision: Revision
        let evidence: [EvidenceRef]
        final class Live: Sendable {
            let snapshot = Mutex<Approval.Current?>(nil)
            let time = Mutex<UInt64>(100)
        }
        let live = Live()
        let bytes = Data("Synthetic\n".utf8)

        init(version: UInt64 = 1, run: RunKey = RunKey(id: UUID(), epoch: 2),
             project: UUID = UUID()) throws {
            scope = Scope(run: run, projectID: project, mode: .replay, source: .files)
            revision = Revision(rawValue: version)
            evidence = [EvidenceRef(run: run, id: UUID())]
            let review = Approval.ReviewState(scope: scope, revision: revision,
                                              evidence: evidence, recipeVersion: Revision(rawValue: 7))
            approval = try Approval(review: review, bytes: bytes, purpose: .handoff,
                                    fence: Fence(scope: scope, revision: revision),
                                    sha256: { Data(SHA256.hash(data: $0)) },
                                    nowMs: { [live] in live.time.withLock { $0 } },
                                    current: { [live] in live.snapshot.withLock { $0 } })
            update()
        }

        var command: Command { .approve(scope.run, revision, previewID: approval.preview.id) }

        func update(_ effect: Effect? = nil, project: UUID? = nil, revision: Revision? = nil,
                    evidence: [EvidenceRef]? = nil, allowed: Bool = true) {
            let active = Scope(run: scope.run, projectID: project ?? scope.projectID,
                             mode: scope.mode, source: .files)
            let policy = Policy.Context(scope: active, revision: revision ?? self.revision,
                                        expected: effect ?? .stage(approval.output),
                                        available: [.write], allowed: allowed ? [.write] : [])
            live.snapshot.withLock { $0 = Approval.Current(policy: policy, evidence: evidence ?? self.evidence) }
        }

        func admit(_ ticket: Ticket, as effect: Effect? = nil) throws {
            try approval.admit(ticket, now: live.time.withLock { $0 }, effectID: effect ?? ticket.effect)
        }

        func prepare() throws -> Stage {
            try admit(approval.approve(command))
            let stage = Stage(output: approval.output, id: UUID())
            update(.publish(stage))
            return stage
        }
    }

    @Test func exactBytesAndSingleUse() throws {
        let f = try Fixture()
        let a = f.approval
        #expect(a.preview.bytes == f.bytes)
        #expect(a.output.sha256 == Data(SHA256.hash(data: f.bytes)))
        #expect(a.output.byteCount == UInt64(f.bytes.count))
        #expect(a.output.target == a.preview.target)
        #expect(a.output.recipeVersion == Revision(rawValue: 7))
        let first = try a.approve(f.command)
        #expect(first.effect == .stage(a.output))
        try f.admit(first)
        let stage = Stage(output: a.output, id: UUID())
        f.update(.publish(stage))
        f.live.time.withLock { $0 = 30_099 }
        let second = try a.publication(for: stage)
        #expect(first.nonce != second.nonce)
        #expect(second.expiresAtMs == first.expiresAtMs)
        #expect(second.expiresAtMs == 30_100)
        try f.admit(second)
        #expect(throws: Reason.stale) { try f.admit(second) }
    }

    @Test func f07EditRequiresFreshPreviewAndGesture() throws {
        let old = try Fixture()
        old.update(revision: Revision(rawValue: 2))
        #expect(throws: Reason.stale) { try old.approval.approve(old.command) }
        let fresh = try Fixture(version: 2, run: old.scope.run, project: old.scope.projectID)
        #expect(old.approval.preview.target != fresh.approval.preview.target)
        #expect(old.approval.preview.id != fresh.approval.preview.id)
        try fresh.admit(fresh.approval.approve(fresh.command))
        let other = try Fixture(run: old.scope.run, project: old.scope.projectID)
        #expect(throws: Reason.stale) { try other.approval.approve(old.command) }
    }

    @Test func nativeCommandAndDoubleClick() throws {
        let f = try Fixture()
        #expect(throws: Reason.stale) {
            try f.approval.approve(.requestPreview(f.scope.run, f.revision))
        }
        #expect(throws: Reason.stale) { try f.approval.approve(f.command) }
        let g = try Fixture()
        let first = try g.approval.approve(g.command)
        #expect(throws: Reason.stale) { try g.approval.approve(g.command) }
        #expect(throws: Reason.stale) { try g.admit(first) }
    }

    @Test func admissionRequiredEvenAfterFailedAttempt() throws {
        let f = try Fixture()
        let ticket = try f.approval.approve(f.command)
        let stage = Stage(output: f.approval.output, id: UUID())
        f.update(.publish(stage))
        #expect(throws: Reason.stale) { try f.approval.publication(for: stage) }
        f.update()
        #expect(throws: Reason.stale) { try f.admit(ticket) }
        let g = try Fixture()
        let first = try g.approval.approve(g.command)
        #expect(throws: Reason.mismatch) { try g.admit(first, as: .propose) }
        let fake = Stage(output: g.approval.output, id: UUID())
        g.update(.publish(fake))
        #expect(throws: Reason.stale) { try g.approval.publication(for: fake) }
    }

    @Test func lockRevocationProjectAndEvidence() throws {
        let f = try Fixture()
        let ticket = try f.approval.approve(f.command)
        f.approval.invalidate(reason: .interrupted)
        #expect(throws: Reason.interrupted) { try f.admit(ticket) }
        let g = try Fixture()
        let stage = try g.prepare()
        let publish = try g.approval.publication(for: stage)
        g.update(.publish(stage), allowed: false)
        #expect(throws: Reason.denied) { try g.admit(publish) }
        let h = try Fixture()
        h.update(project: UUID())
        #expect(throws: Reason.stale) { try h.approval.approve(h.command) }
        let i = try Fixture()
        let grant = try i.approval.approve(i.command)
        i.update(evidence: [EvidenceRef(run: i.scope.run, id: UUID())])
        #expect(throws: Reason.stale) { try i.admit(grant) }
    }

    @Test func expirationAndClockFaults() throws {
        for value: UInt64 in [99, .max] {
            let f = try Fixture()
            f.live.time.withLock { $0 = value }
            #expect(throws: Reason.expired) { try f.approval.approve(f.command) }
        }
        let f = try Fixture()
        let first = try f.approval.approve(f.command)
        f.live.time.withLock { $0 = 30_100 }
        #expect(throws: Reason.expired) {
            try f.approval.admit(first, now: 100, effectID: first.effect)
        }
        let g = try Fixture()
        let stage = try g.prepare()
        g.live.time.withLock { $0 = 30_100 }
        #expect(throws: Reason.expired) { try g.approval.publication(for: stage) }
        let h = try Fixture()
        let publication = try h.approval.publication(for: h.prepare())
        h.live.time.withLock { $0 = 30_100 }
        #expect(throws: Reason.expired) { try h.admit(publication) }
    }

    @Test func stageIdentityAndOutputSubstitution() throws {
        let f = try Fixture()
        let actual = try f.prepare()
        let substitute = Stage(output: actual.output, id: UUID())
        #expect(throws: Reason.mismatch) { try f.approval.publication(for: substitute) }
        let g = try Fixture()
        let original = try g.prepare()
        let altered = Stage(output: actual.output, id: original.id)
        g.update(.publish(altered))
        #expect(throws: Reason.mismatch) { try g.approval.publication(for: altered) }
    }

    @Test func alteredBindingCannotBePublishedEvenIfPolicyExpectsIt() throws {
        for field in 0..<3 {
            let f = try Fixture()
            let stage = try f.prepare()
            let output = stage.output
            let binding = try #require(OutputBinding(
                target: output.target,
                sha256: field == 0 ? Data(repeating: 0, count: 32) : output.sha256,
                byteCount: output.byteCount + (field == 1 ? 1 : 0),
                recipeVersion: field == 2 ? nil : output.recipeVersion))
            let changed = Stage(output: binding, id: stage.id)
            f.update(.publish(changed))
            #expect(throws: Reason.mismatch) { try f.approval.publication(for: changed) }
        }
    }

    @Test func stageReplayAndOldEpoch() throws {
        let f = try Fixture()
        let ticket = try f.approval.approve(f.command)
        try f.admit(ticket)
        #expect(throws: Reason.stale) { try f.admit(ticket) }
        let g = try Fixture()
        let stale = RunKey(id: g.scope.run.id, epoch: 1)
        #expect(throws: Reason.stale) {
            try g.approval.approve(.approve(stale, g.revision, previewID: g.approval.preview.id))
        }
    }
}
