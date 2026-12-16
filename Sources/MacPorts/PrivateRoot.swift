import Darwin
import Foundation

/// Keep on the storage actor. Borrowed descriptors must never escape or be closed by callers.
final class PrivateRoot {
    enum Failure: Error { case unsafeDirectory }

    static func ownedByUser(_ info: stat) -> Bool {
        info.st_uid == getuid() && getuid() == geteuid()
    }

    private final class Directory {
        let fd: Int32

        init(_ descriptor: Int32) throws {
            guard descriptor >= 0 else { throw Failure.unsafeDirectory }
            fd = descriptor
        }

        deinit { close(fd) }

        func verify(isPrivate: Bool) throws -> stat {
            var info = stat()
            var volume = statfs()
            guard fstat(fd, &info) == 0,
                  fstatfs(fd, &volume) == 0, volume.f_flags & UInt32(MNT_LOCAL) != 0,
                  info.st_mode & S_IFMT == S_IFDIR,
                  PrivateRoot.ownedByUser(info),
                  isPrivate ? info.st_mode & 0o7777 == 0o700 : info.st_mode & 0o022 == 0
            else { throw Failure.unsafeDirectory }

            // Darwin reports ENOENT for a descriptor without an extended ACL.
            // Refuse every ACL, including inherited entries, and every other lookup error.
            if let acl = acl_get_fd_np(fd, ACL_TYPE_EXTENDED) {
                acl_free(UnsafeMutableRawPointer(acl))
                throw Failure.unsafeDirectory
            }
            guard errno == ENOENT else { throw Failure.unsafeDirectory }
            return info
        }

        func child(_ name: String, create: Bool) throws -> Directory {
            if create, mkdirat(fd, name, 0o700) != 0, errno != EEXIST {
                throw Failure.unsafeDirectory
            }
            return try Directory(openat(fd, name, O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC))
        }
    }

    private let supportPath: String
    private let fixture: Bool
    private let support: Directory
    private let app: Directory
    private let outputs: Directory

    convenience init() throws {
        guard let url = FileManager.default.urls(for: .applicationSupportDirectory,
                                                 in: .userDomainMask).first,
              url.isFileURL, url.path.hasPrefix("/") else { throw Failure.unsafeDirectory }
        try self.init(path: url.path, fixture: false)
    }

    #if DEBUG
    // Only an existing private UUID directory directly under the system temporary root.
    convenience init(fixtureID: UUID) throws {
        guard let parent = realpath(FileManager.default.temporaryDirectory.path, nil)
        else { throw Failure.unsafeDirectory }
        defer { free(parent) }
        try self.init(path: String(cString: parent) + "/" + fixtureID.uuidString, fixture: true)
    }
    #endif

    private static func anchor(_ path: String) throws -> Directory {
        try Directory(open(path, O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC))
    }

    private init(path: String, fixture: Bool) throws {
        supportPath = path
        self.fixture = fixture
        support = try Self.anchor(path)
        let base = try support.verify(isPrivate: fixture)
        app = try support.child("Oncepath", create: true)
        try Self.check(app, against: support.child("Oncepath", create: false), device: base.st_dev)
        try Self.check(support, against: Self.anchor(path), device: base.st_dev, isPrivate: fixture)
        outputs = try app.child("Outputs", create: true)
        try revalidate()
    }

    private static func check(_ held: Directory, against current: Directory,
                              device: dev_t, isPrivate: Bool = true) throws {
        let original = try held.verify(isPrivate: isPrivate)
        let named = try current.verify(isPrivate: isPrivate)
        guard original.st_dev == device, named.st_dev == device, original.st_ino == named.st_ino
        else { throw Failure.unsafeDirectory }
    }

    private func revalidate() throws {
        let device = try support.verify(isPrivate: fixture).st_dev
        try Self.check(support, against: Self.anchor(supportPath), device: device, isPrivate: fixture)
        try Self.check(app, against: support.child("Oncepath", create: false), device: device)
        try Self.check(outputs, against: app.child("Outputs", create: false), device: device)
    }

    /// Recheck before use and before reporting success. A failed postcheck does not undo an effect.
    func withDirectories<T>(_ body: (_ app: Int32, _ outputs: Int32) throws -> T) throws -> T {
        try revalidate()
        let result = try body(app.fd, outputs.fd)
        try revalidate()
        return result
    }
}
