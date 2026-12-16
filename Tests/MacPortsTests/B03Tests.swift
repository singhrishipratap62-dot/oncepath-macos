#if DEBUG
import Darwin
import Foundation
import Testing
@testable import MacPorts

struct B03Tests {
    private let files = FileManager.default

    private func create(_ url: URL) throws {
        try files.createDirectory(at: url, withIntermediateDirectories: false,
                                  attributes: [.posixPermissions: 0o700])
    }

    private func fixture(_ body: (UUID, URL) throws -> Void) throws {
        let id = UUID()
        let root = files.temporaryDirectory.appendingPathComponent(id.uuidString)
        try create(root)
        defer { try? files.removeItem(at: root) }
        try body(id, root)
    }

    @Test func privateCreationAndReopen() throws {
        try fixture { id, root in
            let first = try PrivateRoot(fixtureID: id)
            let second = try PrivateRoot(fixtureID: id)
            try first.withDirectories { app, output in
                for fd in [app, output] {
                    var info = stat()
                    try #require(fstat(fd, &info) == 0)
                    #expect(info.st_mode & 0o7777 == 0o700)
                    #expect(info.st_uid == getuid())
                    #expect(fcntl(fd, F_GETFD) & FD_CLOEXEC != 0)
                }
            }
            try second.withDirectories { _, _ in }
            #expect(try files.contentsOfDirectory(atPath: root.path) == ["Oncepath"])
        }
    }

    @Test func wrongOwner() {
        var info = stat()
        info.st_uid = getuid() &+ 1
        #expect(!PrivateRoot.ownedByUser(info))
    }

    @Test(arguments: ["Oncepath", "Oncepath/Outputs"])
    func linkedDirectory(_ component: String) throws {
        try fixture { id, root in
            let target = root.appendingPathComponent("sentinel")
            try create(target)
            if component.contains("/") { try create(root.appendingPathComponent("Oncepath")) }
            try files.createSymbolicLink(at: root.appendingPathComponent(component),
                                         withDestinationURL: target)
            #expect(throws: PrivateRoot.Failure.self) { try PrivateRoot(fixtureID: id) }
            #expect(try files.contentsOfDirectory(atPath: target.path).isEmpty)
        }
    }

    @Test(arguments: ["Oncepath", "Oncepath/Outputs"])
    func replacedDirectory(_ component: String) throws {
        try fixture { id, root in
            let held = try PrivateRoot(fixtureID: id)
            let victim = root.appendingPathComponent(component)
            try files.moveItem(at: victim, to: root.appendingPathComponent("old"))
            try create(victim)
            #expect(throws: PrivateRoot.Failure.self) {
                try held.withDirectories { _, _ in Issue.record("Entered after replacement") }
            }
            #expect(try files.contentsOfDirectory(atPath: victim.path).isEmpty)
        }
    }

    @Test func unsafeModeDuringUse() throws {
        try fixture { id, root in
            let held = try PrivateRoot(fixtureID: id)
            let path = root.appendingPathComponent("Oncepath/Outputs").path
            #expect(throws: PrivateRoot.Failure.self) {
                try held.withDirectories { _, output in
                    try #require(fchmod(output, 0o750) == 0)
                }
            }
            #expect(throws: PrivateRoot.Failure.self) { try PrivateRoot(fixtureID: id) }
            var info = stat()
            try #require(lstat(path, &info) == 0)
            #expect(info.st_mode & 0o777 == 0o750)
        }
    }

    @Test func refusesNonPrivateFixture() throws {
        try fixture { id, root in
            try #require(chmod(root.path, 0o750) == 0)
            #expect(throws: PrivateRoot.Failure.self) { try PrivateRoot(fixtureID: id) }
            #expect(try files.contentsOfDirectory(atPath: root.path).isEmpty)
        }
    }

    @Test(arguments: [false, true])
    func extendedACL(inherited: Bool) throws {
        try fixture { id, root in
            let app = root.appendingPathComponent("Oncepath")
            let source = root.appendingPathComponent("source")
            try create(source)
            let command = Process()
            command.executableURL = URL(fileURLWithPath: "/bin/chmod")
            command.arguments = ["+a", "everyone allow list,directory_inherit", source.path]
            try command.run()
            command.waitUntilExit()
            try #require(command.terminationStatus == 0)
            let candidate = inherited ? source.appendingPathComponent("child") : source
            if inherited { try create(candidate) }
            try files.moveItem(at: candidate, to: app)
            var info = stat()
            try #require(lstat(app.path, &info) == 0)
            try #require(info.st_mode & 0o777 == 0o700)
            #expect(throws: PrivateRoot.Failure.self) { try PrivateRoot(fixtureID: id) }
            #expect(try files.contentsOfDirectory(atPath: app.path).isEmpty)
        }
    }
}
#endif
