#if DEBUG
import Darwin
import Foundation
import SQLite3
import Testing
@testable import MacPorts

struct B06Tests {
    private func fixture(_ body: (UUID, URL) async throws -> Void) async throws {
        let id = UUID()
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(id.uuidString)
        try files.createDirectory(at: root, withIntermediateDirectories: false,
                                  attributes: [.posixPermissions: 0o700])
        defer { try? files.removeItem(at: root) }
        try await body(id, root.appendingPathComponent("Oncepath/Oncepath.sqlite"))
    }

    @Test func bindingsAndColdReopen() async throws {
        try await fixture { id, file in
            let project = Database.Value.id(UUID())
            let values: [Database.Value] = [.text("'\0; DROP TABLE projects"), .null,
                                            .blob(Data()), .integer(.min), .blob(Data([0, 255]))]
            try await Database(fixtureID: id).transaction { db in
                let rows = try db.statement("SELECT ?, ?, ?, ?, ?", values)
                #expect(rows == [values])
                try db.statement("INSERT INTO projects VALUES (?, ?, 1)", [project, .blob(Data([1]))])
                for suffix in ["", "-journal"] {
                    var info = stat()
                    try #require(lstat(file.path + suffix, &info) == 0)
                    #expect(info.st_mode & 0o7777 == 0o600)
                    #expect(info.st_uid == getuid())
                }
            }
            #expect(!FileManager.default.fileExists(atPath: file.path + "-journal"))
            let result = try await Database(fixtureID: id).transaction {
                try $0.statement("SELECT id,revision FROM projects")
            }
            #expect(result == [[project, .integer(1)]])
        }
    }

    @Test func rollbackFirstChange() async throws {
        try await fixture { id, _ in
            await #expect(throws: Database.Failure.statement) {
                try await Database(fixtureID: id).transaction { db in
                    try db.statement("INSERT INTO projects VALUES (?, ?, 1)", [.id(UUID()), .blob(Data())])
                    try db.statement("INSERT INTO mutes VALUES (?, ?, 0)", [.id(UUID()), .blob(Data())])
                }
            }
            let rows = try await Database(fixtureID: id).transaction { try $0.statement("SELECT * FROM projects") }
            #expect(rows.isEmpty)
        }
    }

    @Test func cancelBeforeCommit() async throws {
        try await fixture { id, _ in
            let task = Task {
                try await Database(fixtureID: id).transaction { db in
                    try db.statement("INSERT INTO projects VALUES (?, ?, 1)", [.id(UUID()), .blob(Data())])
                    withUnsafeCurrentTask { $0?.cancel() }
                }
            }
            await #expect(throws: CancellationError.self) { try await task.value }
            let rows = try await Database(fixtureID: id).transaction { try $0.statement("SELECT * FROM projects") }
            #expect(rows.isEmpty)
        }
    }

    @Test func writerContentionAndStatementGuards() async throws {
        try await fixture { id, _ in
            let db = Database(fixtureID: id)
            let other = try PrivateRoot(fixtureID: id)
            try other.withDirectories { app, _ in
                try #require(flock(app, LOCK_EX | LOCK_NB) == 0)
            }
            await #expect(throws: Database.Failure.unsafeFile) {
                try await db.transaction { _ in Issue.record("admitted competing writer") }
            }
            try other.withDirectories { app, _ in
                try #require(flock(app, LOCK_UN) == 0)
            }
            try await db.transaction { store in
                for sql: StaticString in ["SELECT ?", "SELECT 1; SELECT 2", "COMMIT", "PRAGMA user_version=2"] {
                    #expect(throws: Database.Failure.statement) { try store.statement(sql) }
                }
            }
            await #expect(throws: Database.Failure.statement) { try await db.statement("SELECT 1") }
        }
    }

    @Test func exactScopeAndCascade() async throws {
        try await fixture { id, _ in
            let db = Database(fixtureID: id)
            let a = Database.Value.id(UUID()), b = Database.Value.id(UUID())
            try await db.transaction { store in
                for project in [a, b] {
                    try store.statement("INSERT INTO projects VALUES (?, ?, 1)", [project, .blob(Data())])
                    try store.statement("INSERT INTO preferences VALUES (?, 'grouping', ?, 'explicit', 1, 0)",
                                        [project, .blob(Data([2]))])
                    try store.statement("INSERT INTO patterns VALUES (?, ?, 0, 1)", [project, .blob(Data())])
                    try store.statement("INSERT INTO mutes VALUES (?, ?, 0)", [project, .blob(Data())])
                }
                try store.statement("DELETE FROM projects WHERE id=?", [a])
            }
            try await db.transaction { store in
                for sql: StaticString in ["SELECT projectId FROM preferences", "SELECT projectId FROM patterns",
                                          "SELECT projectId FROM mutes"] {
                    let rows = try store.statement(sql)
                    #expect(rows == [[b]])
                }
            }
        }
    }

    @Test(arguments: ["PRAGMA user_version=2", "PRAGMA user_version=0", "DROP TABLE audit"])
    func rejectsMigrationOrDrift(sql: String) async throws {
        try await fixture { id, file in
            try await Database(fixtureID: id).transaction { _ in }
            var handle: OpaquePointer?
            try #require(sqlite3_open(file.path, &handle) == SQLITE_OK)
            let result = sqlite3_exec(handle, sql, nil, nil, nil)
            try #require(sqlite3_close(handle) == SQLITE_OK)
            try #require(result == SQLITE_OK)
            let before = try Data(contentsOf: file)
            await #expect(throws: Database.Failure.self) {
                try await Database(fixtureID: id).transaction { _ in Issue.record("accepted invalid schema") }
            }
            #expect(try Data(contentsOf: file) == before)
        }
    }

    @Test func corruptStore() async throws {
        try await fixture { id, file in
            try await Database(fixtureID: id).transaction { _ in }
            var bytes = try Data(contentsOf: file)
            bytes[100] = 0
            try bytes.write(to: file)
            await #expect(throws: Database.Failure.self) {
                try await Database(fixtureID: id).transaction { _ in Issue.record("accepted corruption") }
            }
            #expect(try Data(contentsOf: file) == bytes)
        }
    }

    @Test(arguments: ["", "-journal", "-wal", "-shm"])
    func unsafeFiles(suffix: String) async throws {
        try await fixture { id, file in
            let db = Database(fixtureID: id)
            try await db.transaction { _ in }
            let path = file.path + suffix
            if !suffix.isEmpty { try Data().write(to: URL(fileURLWithPath: path)) }
            try #require(chmod(path, 0o644) == 0)
            await #expect(throws: Database.Failure.unsafeFile) {
                try await db.transaction { _ in }
            }
            try #require(unlink(path) == 0)
            try #require(symlink("sentinel", path) == 0)
            await #expect(throws: Database.Failure.unsafeFile) {
                try await db.transaction { _ in }
            }
        }
    }
}
#endif
