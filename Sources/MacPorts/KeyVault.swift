import CryptoKit
import Foundation
import Security

/// Reads or first creates the one random data key in the user's login Keychain.
/// There is deliberately no update, delete, export, fallback or retry path.
actor KeyVault {
    /// Carries no native status, query or key bytes.
    enum Failure: Error, Equatable, Sendable {
        /// No key and no encrypted records. Only an explicit `create` may follow.
        case setupRequired
        /// Encrypted records exist without their key. Keep the store closed.
        case missing
        case locked, denied, invalid, unavailable
    }

    /// The only Keychain operations this type can perform.
    struct Access: Sendable {
        let read: @Sendable (_ service: String) -> (status: OSStatus, data: Data?)
        let add: @Sendable (_ service: String, _ key: Data) -> OSStatus

        static let live = Access(
            read: { service in
                var query = KeyVault.item(service)
                query[kSecReturnData] = true
                query[kSecMatchLimit] = kSecMatchLimitOne
                var result: CFTypeRef?
                let status = SecItemCopyMatching(query as CFDictionary, &result)
                return (status, result as? Data)
            },
            add: { service, key in
                var attributes = KeyVault.item(service)
                attributes[kSecAttrLabel] = "Oncepath data key"
                attributes[kSecValueData] = key
                return SecItemAdd(attributes as CFDictionary, nil)
            }
        )
    }

    static let liveService = "local.oncepath.app.data-key"
    private static let keyBytes = 32

    private let service: String
    private let access: Access

    init() {
        service = Self.liveService
        access = .live
    }

    #if DEBUG
    /// Tests never use the live service name.
    init(testID: UUID, access: Access) {
        service = "\(Self.liveService).test.\(testID.uuidString)"
        self.access = access
    }
    #endif

    /// An ad hoc build has no access group, so this names the file-based login
    /// Keychain explicitly. The item never synchronizes.
    static func item(_ service: String) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: "v1",
            kSecAttrSynchronizable: false,
            kSecUseDataProtectionKeychain: false
        ]
    }

    /// Never creates a key. An absent key means setup only when no ciphertext exists.
    func open(ciphertextExists: Bool) throws(Failure) -> SymmetricKey {
        guard let key = try read() else {
            throw ciphertextExists ? .missing : .setupRequired
        }
        return key
    }

    /// Explicit first setup. Returns a key that already exists rather than replacing it.
    func create(ciphertextExists: Bool) throws(Failure) -> SymmetricKey {
        if let existing = try read() { return existing }
        guard !ciphertextExists else { throw .missing }

        let key = SymmetricKey(size: .bits256)
        let status = access.add(service, key.withUnsafeBytes { Data($0) })
        // Another instance may have won the insert. Its key is kept.
        guard status == errSecSuccess || status == errSecDuplicateItem else {
            throw Self.failure(status)
        }
        guard let stored = try read() else { throw .unavailable }
        guard status == errSecDuplicateItem || stored == key else { throw .invalid }
        return stored
    }

    /// Returns nil only when the Keychain positively reports no such item.
    private func read() throws(Failure) -> SymmetricKey? {
        let (status, data) = access.read(service)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw Self.failure(status) }
        guard let data, data.count == Self.keyBytes else { throw .invalid }
        return SymmetricKey(data: data)
    }

    private static func failure(_ status: OSStatus) -> Failure {
        switch status {
        case errSecInteractionNotAllowed, errSecInteractionRequired: .locked
        case errSecAuthFailed, errSecUserCanceled, errSecNoAccessForItem, errSecMissingEntitlement: .denied
        default: .unavailable
        }
    }
}
