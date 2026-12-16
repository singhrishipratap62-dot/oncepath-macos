import Darwin
import Foundation
import SQLite3

/// One synchronous unit of work per connection. No statement or SQLite handle escapes.
actor Database {
    enum Failure: Error { case unsafeFile, invalidStore, unsupportedVersion, statement, closed }

    enum Value: Sendable, Equatable {
        case null, integer(Int64), text(String), blob(Data)

        static func id(_ uuid: UUID) -> Self {
            withUnsafeBytes(of: uuid.uuid) { .blob(Data($0)) }
        }
    }

    private static let name = "Oncepath.sqlite"
    private var root: PrivateRoot?
    private var identity: Identity?
    private var connection: OpaquePointer?
    #if DEBUG
    private var fixtureID: UUID?
    init(fixtureID: UUID) { self.fixtureID = fixtureID }
    #endif
    init() {}

    private func directories() throws -> PrivateRoot {
        if let root { return root }
        #if DEBUG
        if let fixtureID {
            let fixture = try PrivateRoot(fixtureID: fixtureID)
            root = fixture
            return fixture
        }
        #endif
        let live = try PrivateRoot()
        root = live
        return live
    }

    private struct Identity: Equatable {
        let device: dev_t
        let inode: ino_t

        init(_ info: stat) throws {
            guard PrivateRoot.ownedByUser(info), info.st_nlink == 1,
                  info.st_mode & S_IFMT == S_IFREG, info.st_mode & 0o7777 == 0o600
            else { throw Failure.unsafeFile }
            device = info.st_dev
            inode = info.st_ino
        }
    }

    private static func inspect(_ fd: Int32) throws -> Identity {
        var info = stat()
        guard fstat(fd, &info) == 0 else { throw Failure.unsafeFile }
        if let acl = acl_get_fd_np(fd, ACL_TYPE_EXTENDED) {
            acl_free(UnsafeMutableRawPointer(acl))
            throw Failure.unsafeFile
        }
        guard errno == ENOENT else { throw Failure.unsafeFile }
        return try Identity(info)
    }

    private static func named(_ directory: Int32, _ suffix: String = "") throws -> Identity? {
        var info = stat()
        if fstatat(directory, name + suffix, &info, AT_SYMLINK_NOFOLLOW) == 0 {
            return try Identity(info)
        }
        guard errno == ENOENT else { throw Failure.unsafeFile }
        return nil
    }

    private static func checkFiles(_ directory: Int32, _ expected: Identity?) throws {
        guard try named(directory) == expected,
              try named(directory, "-wal") == nil, try named(directory, "-shm") == nil
        else { throw Failure.unsafeFile }
        if let journal = try named(directory, "-journal") {
            guard expected != nil else { throw Failure.unsafeFile }
            let fd = openat(directory, name + "-journal", O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
            guard fd >= 0 else { throw Failure.unsafeFile }
            defer { close(fd) }
            guard try inspect(fd) == journal else { throw Failure.unsafeFile }
        }
    }

    /// SQLite's Unix VFS needs a pathname. Derive it from B03 and recheck the
    /// directory entry without closing another database fd while SQLite holds locks.
    private func withConnection<T>(_ directory: Int32, _ body: (Bool) throws -> T) throws -> T {
        // Lock the directory because locking the database conflicts with SQLite.
        guard flock(directory, LOCK_EX | LOCK_NB) == 0 else { throw Failure.unsafeFile }
        defer { flock(directory, LOCK_UN) }
        let existing = try Self.named(directory)
        guard identity == nil || identity == existing else { throw Failure.unsafeFile }
        try Self.checkFiles(directory, existing)
        let flags = O_RDWR | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK
        let fd = openat(directory, Self.name, flags | (existing == nil ? O_CREAT | O_EXCL : 0), 0o600)
        guard fd >= 0 else { throw Failure.unsafeFile }
        defer { close(fd) }
        let held = try Self.inspect(fd)
        var parent = stat()
        guard fstat(directory, &parent) == 0, parent.st_dev == held.device,
              existing == nil || existing == held else { throw Failure.unsafeFile }
        if existing != nil {
            // Never bootstrap a truncated file or open a WAL store in rollback mode.
            var header = [UInt8](repeating: 0, count: 20)
            guard pread(fd, &header, header.count, 0) == header.count,
                  header[18] == 1, header[19] == 1 else { throw Failure.invalidStore }
        }
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        guard fcntl(fd, F_GETPATH, &path) == 0 else { throw Failure.unsafeFile }
        try Self.checkFiles(directory, held)
        var handle: OpaquePointer?
        let result = sqlite3_open_v2(path, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOFOLLOW, nil)
        guard result == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw Failure.invalidStore
        }
        // Bound individual records even when opening an untrusted file.
        sqlite3_limit(handle, SQLITE_LIMIT_LENGTH, 1 << 20)
        connection = handle
        defer {
            if connection != nil { sqlite3_close_v2(handle) }
            connection = nil
        }
        identity = held
        try Self.checkFiles(directory, held)
        let value = try body(existing == nil)
        guard sqlite3_close(handle) == SQLITE_OK else { throw Failure.closed }
        connection = nil
        guard try Self.inspect(fd) == held else { throw Failure.unsafeFile }
        try Self.checkFiles(directory, held)
        return value
    }

    func transaction<T: Sendable>(_ body: @Sendable (isolated Database) throws -> T) throws -> T {
        guard connection == nil else { throw Failure.statement }
        try Task.checkCancellation()
        let root = try directories()
        return try root.withDirectories { directory, _ in
            try withConnection(directory) { fresh in
                try configure()
                try run("BEGIN IMMEDIATE")
                do {
                    try validateSchema(fresh: fresh)
                    if fresh {
                        // A cancelled first change must leave a valid empty schema.
                        try root.withDirectories { app, _ in try Self.checkFiles(app, identity) }
                        try run("COMMIT")
                        try run("BEGIN IMMEDIATE")
                    }
                    let result = try body(self)
                    try root.withDirectories { app, _ in try Self.checkFiles(app, identity) }
                    try Task.checkCancellation()
                    try run("COMMIT")
                    return result
                } catch {
                    try run("ROLLBACK")
                    throw error
                }
            }
        }
    }

    private func configure() throws {
        try run("PRAGMA trusted_schema=OFF")
        try run("PRAGMA temp_store=MEMORY")
        try run("PRAGMA foreign_keys=ON")
        try run("PRAGMA synchronous=FULL")
        guard try run("PRAGMA trusted_schema") == [[.integer(0)]],
              try run("PRAGMA foreign_keys") == [[.integer(1)]],
              try run("PRAGMA secure_delete=ON") == [[.integer(1)]],
              try run("PRAGMA journal_mode") == [[.text("delete")]]
        else { throw Failure.invalidStore }
    }

    private func validateSchema(fresh: Bool) throws {
        let version = try run("PRAGMA user_version")
        if fresh {
            guard version == [[.integer(0)]] else { throw Failure.invalidStore }
            for sql in Self.schema { try run(sql) }
            try run("PRAGMA user_version=1")
        } else if version != [[.integer(1)]] {
            throw Failure.unsupportedVersion
        }
        guard try run("SELECT sql FROM sqlite_schema WHERE sql IS NOT NULL ORDER BY name LIMIT 8")
                == Self.schema.map({ [.text($0)] }),
              try run("PRAGMA integrity_check(1)") == [[.text("ok")]],
              try run("SELECT 1 FROM pragma_foreign_key_check LIMIT 1").isEmpty
        else { throw Failure.invalidStore }
    }

    // UUIDs use 16 exact bytes. Timestamps are UTC seconds. Domain adapters own
    // field allowlists and must seal private values before binding.
    private static let schema = [
        """
        CREATE TABLE audit(
          run BLOB PRIMARY KEY CHECK(length(run)=16), day INTEGER NOT NULL,
          outcome TEXT NOT NULL, stage TEXT NOT NULL, durationBucket INTEGER NOT NULL,
          errorCode TEXT
        ) STRICT
        """,
        """
        CREATE TABLE journal(
          run BLOB PRIMARY KEY CHECK(length(run)=16),
          randomStageId BLOB NOT NULL CHECK(length(randomStageId)=16),
          randomTargetId BLOB NOT NULL CHECK(length(randomTargetId)=16),
          objectIdentity BLOB, phase TEXT NOT NULL, sealedDigest BLOB,
          byteCount INTEGER CHECK(byteCount>=0), updated INTEGER NOT NULL
        ) STRICT
        """,
        """
        CREATE TABLE mutes(
          projectId BLOB NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
          shape BLOB NOT NULL, mutedUntil INTEGER NOT NULL, PRIMARY KEY(projectId,shape)
        ) STRICT
        """,
        """
        CREATE TABLE patterns(
          projectId BLOB NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
          shape BLOB NOT NULL, day INTEGER NOT NULL, count INTEGER NOT NULL CHECK(count>=0),
          PRIMARY KEY(projectId,shape,day)
        ) STRICT
        """,
        """
        CREATE TABLE preferences(
          projectId BLOB NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
          key TEXT NOT NULL CHECK(key='grouping'), sealedValue BLOB NOT NULL,
          source TEXT NOT NULL, revision INTEGER NOT NULL CHECK(revision>=0),
          updated INTEGER NOT NULL, PRIMARY KEY(projectId,key)
        ) STRICT
        """,
        """
        CREATE TABLE projects(
          id BLOB PRIMARY KEY CHECK(length(id)=16), sealedName BLOB NOT NULL,
          revision INTEGER NOT NULL CHECK(revision>=0)
        ) STRICT
        """,
        """
        CREATE TABLE recipes(
          id BLOB NOT NULL CHECK(length(id)=16), version INTEGER NOT NULL CHECK(version>0),
          sealedBody BLOB NOT NULL, sealedTitle BLOB NOT NULL,
          category TEXT NOT NULL CHECK(category IN ('project','meeting','other')),
          provenance TEXT NOT NULL, created INTEGER NOT NULL, state TEXT NOT NULL,
          PRIMARY KEY(id,version)
        ) STRICT
        """
    ]

    @discardableResult
    func statement(_ sql: StaticString, _ bindings: [Value] = []) throws -> [[Value]] {
        let text = sql.description
        guard let verb = text.split(whereSeparator: \.isWhitespace).first,
              ["SELECT", "INSERT", "UPDATE", "DELETE"].contains(String(verb)),
              !text.contains(";"), !text.utf8.contains(0),
              let connection, sqlite3_get_autocommit(connection) == 0
        else { throw Failure.statement }
        return try run(text, bindings)
    }

    @discardableResult
    private func run(_ sql: String, _ bindings: [Value] = []) throws -> [[Value]] {
        var prepared: OpaquePointer?
        guard let connection,
              sqlite3_prepare_v2(connection, sql, -1, &prepared, nil) == SQLITE_OK,
              let prepared else { throw Failure.statement }
        defer { sqlite3_finalize(prepared) }
        guard sqlite3_bind_parameter_count(prepared) == bindings.count else { throw Failure.statement }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (offset, value) in bindings.enumerated() {
            let index = Int32(offset + 1)
            let status: Int32
            switch value {
            case .null: status = sqlite3_bind_null(prepared, index)
            case .integer(let n): status = sqlite3_bind_int64(prepared, index, n)
            case .text(let text):
                guard let size = Int32(exactly: text.utf8.count) else { throw Failure.statement }
                status = sqlite3_bind_text(prepared, index, text, size, transient)
            case .blob(let bytes):
                guard let size = Int32(exactly: bytes.count) else { throw Failure.statement }
                status = bytes.isEmpty ? sqlite3_bind_zeroblob(prepared, index, 0) :
                    bytes.withUnsafeBytes { sqlite3_bind_blob(prepared, index, $0.baseAddress, size, transient) }
            }
            guard status == SQLITE_OK else { throw Failure.statement }
        }
        var rows = [[Value]]()
        while true {
            switch sqlite3_step(prepared) {
            case SQLITE_DONE: return rows
            case SQLITE_ROW:
                rows.append(try (0..<sqlite3_column_count(prepared)).map { try Self.read(prepared, $0) })
            default: throw Failure.statement
            }
        }
    }

    private static func read(_ statement: OpaquePointer, _ index: Int32) throws -> Value {
        switch sqlite3_column_type(statement, index) {
        case SQLITE_NULL: return .null
        case SQLITE_INTEGER: return .integer(sqlite3_column_int64(statement, index))
        case SQLITE_TEXT:
            guard let pointer = sqlite3_column_text(statement, index),
                  let text = String(bytes: UnsafeBufferPointer(start: pointer,
                      count: Int(sqlite3_column_bytes(statement, index))), encoding: .utf8)
            else { throw Failure.statement }
            return .text(text)
        case SQLITE_BLOB:
            let size = Int(sqlite3_column_bytes(statement, index))
            if size == 0 { return .blob(Data()) }
            guard let pointer = sqlite3_column_blob(statement, index) else { throw Failure.statement }
            return .blob(Data(bytes: pointer, count: size))
        default: throw Failure.statement
        }
    }
}
