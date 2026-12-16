#if DEBUG
import CryptoKit
import Foundation
import Security
import Synchronization
import Testing
@testable import MacPorts

/// Fake statuses only. No test here calls the Security framework's item functions.
struct B04Tests {
    private final class FakeKeychain: Sendable {
        struct State {
            var items: [String: Data] = [:]
            var readStatus: OSStatus?
            var addStatus: OSStatus?
            var racer: Data?
            var dropAdds = false
            var storeInstead: Data?
            var reads = 0
            var adds = 0
        }
        let state = Mutex(State())

        var access: KeyVault.Access {
            .init(read: { service in
                self.state.withLock {
                    $0.reads += 1
                    if let status = $0.readStatus { return (status, nil) }
                    guard let data = $0.items[service] else { return (errSecItemNotFound, nil) }
                    return (errSecSuccess, data)
                }
            }, add: { service, key in
                self.state.withLock {
                    $0.adds += 1
                    if let status = $0.addStatus { return status }
                    if let racer = $0.racer { $0.items[service] = racer }
                    guard $0.items[service] == nil else { return errSecDuplicateItem }
                    if !$0.dropAdds { $0.items[service] = $0.storeInstead ?? key }
                    return errSecSuccess
                }
            })
        }
    }

    private func bytes(_ key: SymmetricKey) -> Data { key.withUnsafeBytes { Data($0) } }

    @Test func setupIsExplicitAndReopensTheSameKey() async throws {
        let fake = FakeKeychain(), id = UUID()
        let vault = KeyVault(testID: id, access: fake.access)
        await #expect(throws: KeyVault.Failure.setupRequired) {
            _ = try await vault.open(ciphertextExists: false)
        }
        #expect(fake.state.withLock { $0.adds } == 0)
        let key = try await vault.create(ciphertextExists: false)
        #expect(key.bitCount == 256)
        let reopened = KeyVault(testID: id, access: fake.access)
        #expect(try await reopened.open(ciphertextExists: true) == key)
        #expect(try await reopened.create(ciphertextExists: true) == key)
        #expect(fake.state.withLock { $0.adds } == 1)
        #expect(fake.state.withLock { Array($0.items.keys) } == ["\(KeyVault.liveService).test.\(id.uuidString)"])

        let other = try await KeyVault(testID: UUID(), access: fake.access).create(ciphertextExists: false)
        #expect(other != key)
    }

    @Test func lostKeyIsNeverReplaced() async throws {
        let fake = FakeKeychain()
        let vault = KeyVault(testID: UUID(), access: fake.access)
        await #expect(throws: KeyVault.Failure.missing) { _ = try await vault.open(ciphertextExists: true) }
        await #expect(throws: KeyVault.Failure.missing) { _ = try await vault.create(ciphertextExists: true) }
        #expect(fake.state.withLock { $0.adds == 0 && $0.items.isEmpty })
    }

    @Test(arguments: [
        (errSecInteractionNotAllowed, KeyVault.Failure.locked),
        (errSecInteractionRequired, .locked),
        (errSecAuthFailed, .denied),
        (errSecUserCanceled, .denied),
        (errSecNoAccessForItem, .denied),
        (errSecMissingEntitlement, .denied),
        (errSecNotAvailable, .unavailable),
        (errSecParam, .unavailable),
        (OSStatus(-1), .unavailable)
    ])
    func refusalStopsWithoutRetryOrCreation(_ status: OSStatus, _ expected: KeyVault.Failure) async {
        for ciphertext in [false, true] {
            let fake = FakeKeychain()
            fake.state.withLock { $0.readStatus = status }
            let vault = KeyVault(testID: UUID(), access: fake.access)
            await #expect(throws: expected) { _ = try await vault.open(ciphertextExists: ciphertext) }
            await #expect(throws: expected) { _ = try await vault.create(ciphertextExists: ciphertext) }
            #expect(fake.state.withLock { $0.reads == 2 && $0.adds == 0 })
        }
        let fake = FakeKeychain()
        fake.state.withLock { $0.addStatus = status }
        let vault = KeyVault(testID: UUID(), access: fake.access)
        await #expect(throws: expected) { _ = try await vault.create(ciphertextExists: false) }
        #expect(fake.state.withLock { $0.adds == 1 && $0.items.isEmpty })
    }

    @Test func concurrentCreatorKeepsTheWinner() async throws {
        let fake = FakeKeychain(), winner = Data(repeating: 7, count: 32)
        fake.state.withLock { $0.racer = winner }
        let key = try await KeyVault(testID: UUID(), access: fake.access).create(ciphertextExists: false)
        #expect(bytes(key) == winner)
    }

    @Test func unverifiedCreationFails() async {
        for (dropped, replacement, expected) in [
            (true, nil, KeyVault.Failure.unavailable),
            (false, Data(repeating: 9, count: 32), .invalid)
        ] as [(Bool, Data?, KeyVault.Failure)] {
            let fake = FakeKeychain()
            fake.state.withLock { $0.dropAdds = dropped; $0.storeInstead = replacement }
            let vault = KeyVault(testID: UUID(), access: fake.access)
            await #expect(throws: expected) { _ = try await vault.create(ciphertextExists: false) }
        }
    }

    @Test(arguments: [0, 16, 31, 33])
    func malformedItemIsPreservedAndNeverDescribed(_ count: Int) async {
        let fake = FakeKeychain(), id = UUID(), marker = Data(repeating: 0x5A, count: count)
        let service = "\(KeyVault.liveService).test.\(id.uuidString)"
        fake.state.withLock { $0.items[service] = marker }
        let vault = KeyVault(testID: id, access: fake.access)
        do {
            _ = try await vault.create(ciphertextExists: false)
            Issue.record("Malformed key accepted")
        } catch {
            #expect(error == .invalid)
            #expect(String(reflecting: error) == "MacPorts.KeyVault.Failure.invalid")
        }
        #expect(fake.state.withLock { $0.items[service] == marker && $0.adds == 0 })
    }

    @Test func itemIsLocalAndNonSynchronizing() {
        let item = KeyVault.item("synthetic")
        #expect(item[kSecAttrSynchronizable] as? Bool == false)
        #expect(item[kSecUseDataProtectionKeychain] as? Bool == false)
        #expect(item[kSecAttrAccessGroup] == nil && item[kSecValueData] == nil)
        #expect(item[kSecAttrService] as? String == "synthetic")
    }
}
#endif
