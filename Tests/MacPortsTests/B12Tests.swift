#if DEBUG
import Core
import Foundation
import SQLite3
import Testing
import TestSupport
@testable import MacPorts

struct B12Tests {
    private let daySeconds: Int64 = 86_400
    private let dayMs: UInt64 = 86_400_000

    private func fixture(_ body: (UUID, URL) async throws -> Void) async throws {
        let id = UUID()
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(id.uuidString)
        try files.createDirectory(at: root, withIntermediateDirectories: false,
                                  attributes: [.posixPermissions: 0o700])
        defer { try? files.removeItem(at: root) }
        try await body(id, root.appendingPathComponent("Oncepath/Oncepath.sqlite"))
    }

    private func rawRows(at file: URL, sql: String) throws -> [[String?]] {
        var handle: OpaquePointer?
        try #require(sqlite3_open_v2(file.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK)
        defer { sqlite3_close(handle) }
        var stmt: OpaquePointer?
        try #require(sqlite3_prepare_v2(handle, sql, -1, &stmt, nil) == SQLITE_OK)
        defer { sqlite3_finalize(stmt) }
        var rows: [[String?]] = []
        while true {
            let step = sqlite3_step(stmt)
            if step == SQLITE_DONE { break }
            try #require(step == SQLITE_ROW)
            let cols = sqlite3_column_count(stmt)
            let row = (0..<cols).map { col -> String? in
                guard sqlite3_column_type(stmt, col) != SQLITE_NULL,
                      let ptr = sqlite3_column_text(stmt, col) else { return nil }
                return String(cString: ptr)
            }
            rows.append(row)
        }
        return rows
    }

    private func execRaw(at file: URL, sql: String) throws {
        var handle: OpaquePointer?
        try #require(sqlite3_open(file.path, &handle) == SQLITE_OK)
        defer { sqlite3_close(handle) }
        try #require(sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK)
    }

    @Test func typedAllowlistAndColdReopen() async throws {
        try await fixture { id, file in
            let clock = ManualClock(startMs: 0, utcSeconds: 100 * daySeconds + 123)
            let ids = IDSource(namespace: 0xB1)
            let writer = Audit(database: Database(fixtureID: id), clock: clock)

            let r1 = ids.next()
            let r2 = ids.next()
            let r3 = ids.next()
            let r4 = ids.next()
            let r5 = ids.next()
            let r6 = ids.next()
            let r7 = ids.next()

            let e1 = try await writer.record(run: r1, outcome: .verified, stage: .verified, elapsedMs: 0)
            let e2 = try await writer.record(run: r2, outcome: .guided, stage: .guided, elapsedMs: 999)
            let e3 = try await writer.record(run: r3, outcome: .blocked, stage: .selecting, elapsedMs: 1_000, errorCode: .denied)
            let e4 = try await writer.record(run: r4, outcome: .partial, stage: .verifying, elapsedMs: 5_000, errorCode: .mismatch)
            let e5 = try await writer.record(run: r5, outcome: .stopped, stage: .staging, elapsedMs: 15_000, errorCode: .interrupted)
            let e6 = try await writer.record(run: r6, outcome: .failed, stage: .publishing, elapsedMs: 60_000, errorCode: .io)
            let e7 = try await writer.record(run: r7, outcome: .unknown, stage: .unknown, elapsedMs: 300_000, errorCode: .unavailable)

            #expect(e1.day == 100)
            #expect(e1.durationBucket == .under1s)
            #expect(e2.durationBucket == .under1s)
            #expect(e3.durationBucket == .under5s)
            #expect(e4.durationBucket == .under15s)
            #expect(e5.durationBucket == .under60s)
            #expect(e6.durationBucket == .under5m)
            #expect(e7.durationBucket == .fiveMinutesOrMore)

            // Duplicate primary key must not silently overwrite.
            await #expect(throws: Database.Failure.statement) {
                try await writer.record(run: r1, outcome: .failed, stage: .failed, elapsedMs: 10, errorCode: .io)
            }

            // Cold reopen with a fresh Database instance.
            let reader = Audit(database: Database(fixtureID: id), clock: clock)
            let loaded = try await reader.entries()
            #expect(loaded.count == 7)
            #expect(Set(loaded.map(\.run)) == [r1, r2, r3, r4, r5, r6, r7])
            #expect(try await reader.entry(for: r1) == e1)
            #expect(try await reader.entry(for: r3) == e3)
            #expect(try await reader.entry(for: UUID()) == nil)

            var info = stat()
            try #require(lstat(file.path, &info) == 0)
            #expect(info.st_mode & 0o7777 == 0o600)
        }
    }

    @Test(arguments: ["duplicate", "list", "single", "invalid"])
    func failedAccessStillPurges(_ operation: String) async throws {
        try await fixture { id, file in
            let clock = ManualClock(startMs: 0, utcSeconds: 0)
            let audit = Audit(database: Database(fixtureID: id), clock: clock)
            let recent = UUID()
            try await audit.record(run: UUID(), outcome: .verified, stage: .verified, elapsedMs: 1)
            clock.setUTC(seconds: daySeconds)
            try await audit.record(run: recent, outcome: .guided, stage: .guided, elapsedMs: 1)
            clock.setUTC(seconds: 7 * daySeconds)
            if operation == "invalid" {
                await #expect(throws: Audit.Failure.invalidReason) {
                    try await audit.record(run: UUID(), outcome: .verified, stage: .verified,
                                           elapsedMs: 1, errorCode: .io)
                }
            } else if operation == "duplicate" {
                await #expect(throws: Database.Failure.statement) {
                    try await audit.record(run: recent, outcome: .guided, stage: .guided, elapsedMs: 2)
                }
            } else {
                try execRaw(at: file, sql: "UPDATE audit SET stage='invalid' WHERE day=1")
                if operation == "single" {
                    await #expect(throws: Audit.Failure.invalidRecord) { try await audit.entry(for: recent) }
                } else {
                    await #expect(throws: Audit.Failure.invalidRecord) { try await audit.entries() }
                }
            }
            #expect(try rawRows(at: file, sql: "SELECT day FROM audit") == [["1"]])
        }
    }

    @Test func sevenUTCDaysBoundary() async throws {
        try await fixture { id, file in
            let clock = ManualClock(startMs: 0, utcSeconds: daySeconds - 1) // Day 0 at 23:59:59Z
            let audit = Audit(database: Database(fixtureID: id), clock: clock)
            let day0Run = UUID()
            let day1Run = UUID()

            let e0 = try await audit.record(run: day0Run, outcome: .verified, stage: .verified, elapsedMs: 500)
            #expect(e0.day == 0)

            clock.setUTC(seconds: daySeconds) // Day 1 at 00:00:00Z
            let e1 = try await audit.record(run: day1Run, outcome: .stopped, stage: .reviewing, elapsedMs: 2_000, errorCode: .interrupted)
            #expect(e1.day == 1)

            // Day 6 at 23:59:59Z: rolling 7 UTC calendar days (0...6) still includes Day 0.
            clock.setUTC(seconds: 7 * daySeconds - 1)
            #expect(Set(try await audit.entries()) == [e0, e1])

            // 1 second later -> Day 7 at 00:00:00Z: window is 1...7, so Day 0 is purged.
            clock.setUTC(seconds: 7 * daySeconds)
            let afterDay7 = try await audit.entries()
            #expect(afterDay7 == [e1])
            #expect(try await audit.entry(for: day0Run) == nil)

            // Verify Day 0 row is physically absent on disk after cold reopen.
            let persisted = try rawRows(at: file, sql: "SELECT day FROM audit ORDER BY day ASC")
            #expect(persisted == [["1"]])

            // Day 8 at 00:00:00Z: window is 2...8, so Day 1 is purged.
            clock.setUTC(seconds: 8 * daySeconds)
            #expect(try await audit.entries().isEmpty)

            // Negative UTC seconds use floor division cleanly.
            #expect(Audit.utcDay(from: -1) == -1)
            #expect(Audit.utcDay(from: -daySeconds) == -1)
            #expect(Audit.utcDay(from: -daySeconds - 1) == -2)
        }
    }

    @Test func clockRollback() async throws {
        try await fixture { id, file in
            let clock = ManualClock(startMs: 0, utcSeconds: 20 * daySeconds + 43_200)
            let audit = Audit(database: Database(fixtureID: id), clock: clock)

            let sameDayRun = UUID()
            _ = try await audit.record(run: sameDayRun, outcome: .verified, stage: .verified, elapsedMs: 100)

            // Same-day rollback (12:00:00Z -> 00:01:00Z on Day 20) preserves the row.
            clock.setUTC(seconds: 20 * daySeconds + 60)
            #expect(try await audit.entry(for: sameDayRun)?.day == 20)

            // Cross-day rollback to Day 10 purges future-dated Day 20 rows instead of extending retention.
            clock.setUTC(seconds: 10 * daySeconds)
            #expect(try await audit.entries().isEmpty)
            #expect(try rawRows(at: file, sql: "SELECT count(*) FROM audit") == [["0"]])

            // Record on Day 10, advance to Day 17 to purge, then roll clock back to Day 10.
            let day10Run = UUID()
            _ = try await audit.record(run: day10Run, outcome: .failed, stage: .reading, elapsedMs: 1_500, errorCode: .invalid)
            clock.setUTC(seconds: 17 * daySeconds)
            #expect(try await audit.prune() == 1)

            clock.setUTC(seconds: 10 * daySeconds)
            #expect(try await audit.entries().isEmpty)
            #expect(try await audit.entry(for: day10Run) == nil)
        }
    }

    @Test func invalidReasonAndTamperedRowsFailClosed() async throws {
        try await fixture { id, file in
            let clock = ManualClock(startMs: 0, utcSeconds: 50 * daySeconds)
            let audit = Audit(database: Database(fixtureID: id), clock: clock)

            // Raw string validation rejects arbitrary strings and case/whitespace variants.
            let allReasons: [Reason] = [
                .denied, .expired, .unsupported, .ambiguous, .stale, .budget,
                .unavailable, .invalid, .io, .mismatch, .interrupted
            ]
            for reason in allReasons {
                #expect(try Audit.validatedReason(reason.rawValue) == reason)
            }
            for raw in ["", "ENOENT", "DENIED", "denied ", "disk error /Users/test/private.txt"] {
                #expect(throws: Audit.Failure.invalidReason) {
                    try Audit.validatedReason(raw)
                }
            }
            #expect(try Audit.validatedReason(nil) == nil)

            // Success outcomes cannot carry an errorCode.
            for success in [Audit.Outcome.verified, .guided] {
                await #expect(throws: Audit.Failure.invalidReason) {
                    try await audit.record(run: UUID(), outcome: success, stage: .verified, elapsedMs: 10, errorCode: .denied)
                }
            }
            #expect(try await audit.entries().isEmpty)

            // Tampered SQLite rows fail closed on read instead of surfacing free text.
            let badRun = Data(repeating: 0xAA, count: 16).map { String(format: "%02X", $0) }.joined()
            try execRaw(at: file, sql: """
                INSERT INTO audit (run, day, outcome, stage, durationBucket, errorCode)
                VALUES (X'\(badRun)', 50, 'failed', 'reading', 0, 'UNLISTED_REASON_SECRET')
                """)
            await #expect(throws: Audit.Failure.invalidReason) {
                try await audit.entries()
            }

            try execRaw(at: file, sql: "DELETE FROM audit")
            try execRaw(at: file, sql: """
                INSERT INTO audit (run, day, outcome, stage, durationBucket, errorCode)
                VALUES (X'\(badRun)', 50, 'arbitrary_outcome', 'reading', 0, NULL)
                """)
            await #expect(throws: Audit.Failure.invalidRecord) {
                try await audit.entries()
            }

            try execRaw(at: file, sql: "DELETE FROM audit")
            try execRaw(at: file, sql: """
                INSERT INTO audit (run, day, outcome, stage, durationBucket, errorCode)
                VALUES (X'\(badRun)', 50, 'failed', 'arbitrary_stage', 0, 'io')
                """)
            await #expect(throws: Audit.Failure.invalidRecord) {
                try await audit.entries()
            }

            try execRaw(at: file, sql: "DELETE FROM audit")
            try execRaw(at: file, sql: """
                INSERT INTO audit (run, day, outcome, stage, durationBucket, errorCode)
                VALUES (X'\(badRun)', 50, 'failed', 'reading', 99, 'io')
                """)
            await #expect(throws: Audit.Failure.invalidRecord) {
                try await audit.entries()
            }
        }
    }

    @Test func markersAndColdReopenContainNoFreeText() async throws {
        try await fixture { id, file in
            let clock = ManualClock(startMs: 0, utcSeconds: 30 * daySeconds)
            let audit = Audit(database: Database(fixtureID: id), clock: clock)
            let markers = [
                "ONCEPATH_MARKER_OCR_7F2A",
                "ONCEPATH_MARKER_PATH_9C1E",
                "ONCEPATH_MARKER_RAW_ERR_4B8D"
            ]

            for marker in markers {
                #expect(throws: Audit.Failure.invalidReason) {
                    try Audit.validatedReason(marker)
                }
            }

            let run = UUID()
            _ = try await audit.record(run: run, outcome: .failed, stage: .proposing, elapsedMs: 7_500, errorCode: .unavailable)

            // Cold reopen returns only typed enums; raw SQLite bytes contain no synthetic markers.
            let reopened = Audit(database: Database(fixtureID: id), clock: clock)
            let entries = try await reopened.entries()
            #expect(entries.count == 1)
            #expect(entries.first?.errorCode == .unavailable)

            let rawBytes = try Data(contentsOf: file)
            for marker in markers {
                #expect(rawBytes.range(of: Data(marker.utf8)) == nil)
            }

            // Inject a marker directly into SQLite, verify read rejects it, then clear zeroes it (secure_delete).
            let hexID = Data(repeating: 0x11, count: 16).map { String(format: "%02X", $0) }.joined()
            try execRaw(at: file, sql: """
                INSERT INTO audit (run, day, outcome, stage, durationBucket, errorCode)
                VALUES (X'\(hexID)', 30, 'failed', 'reading', 0, '\(markers[0])')
                """)
            await #expect(throws: Audit.Failure.invalidReason) {
                try await reopened.entries()
            }
            #expect(try await reopened.clear() == 2)
            let afterClear = try Data(contentsOf: file)
            #expect(afterClear.range(of: Data(markers[0].utf8)) == nil)
            #expect(try await Audit(database: Database(fixtureID: id), clock: clock).entries().isEmpty)
        }
    }

    @Test func startupAndAccessPurges() async throws {
        try await fixture { id, file in
            let clock = ManualClock(startMs: 0, utcSeconds: 10 * daySeconds)
            let writer = Audit(database: Database(fixtureID: id), clock: clock)
            let oldRun = UUID()
            _ = try await writer.record(run: oldRun, outcome: .verified, stage: .verified, elapsedMs: 100)

            clock.setUTC(seconds: 16 * daySeconds)
            let recentRun = UUID()
            _ = try await writer.record(run: recentRun, outcome: .blocked, stage: .selecting, elapsedMs: 2_000, errorCode: .denied)

            // Cold reopen after Day 17 starts: startup prunes Day 10 immediately on disk.
            clock.setUTC(seconds: 17 * daySeconds)
            let restarted = Audit(database: Database(fixtureID: id), clock: clock)
            #expect(try await restarted.startup() == 1)
            #expect(try rawRows(at: file, sql: "SELECT day FROM audit") == [["16"]])

            // Access via record() also purges expired rows atomically.
            clock.setUTC(seconds: 23 * daySeconds)
            let newRun = UUID()
            _ = try await restarted.record(run: newRun, outcome: .guided, stage: .guided, elapsedMs: 500)
            #expect(try rawRows(at: file, sql: "SELECT day FROM audit") == [["23"]])

            // Access via entry(for:) purges expired rows atomically.
            clock.setUTC(seconds: 30 * daySeconds)
            #expect(try await restarted.entry(for: newRun) == nil)
            #expect(try rawRows(at: file, sql: "SELECT count(*) FROM audit") == [["0"]])
        }
    }

    @Test func dailyTickPurgeAndClockRollbackRecovery() async throws {
        try await fixture { id, file in
            let clock = ManualClock(startMs: 0, utcSeconds: 100 * daySeconds)
            let audit = Audit(database: Database(fixtureID: id), clock: clock)
            _ = try await audit.record(run: UUID(), outcome: .verified, stage: .verified, elapsedMs: 250)

            let (stream, continuation) = AsyncStream<Int>.makeStream()
            let ticker = Task {
                await audit.runDailyTick { result in
                    if case .success(let removed) = result {
                        continuation.yield(removed)
                    }
                }
            }
            var iterator = stream.makeAsyncIterator()

            // Days 101..106: row from Day 100 remains retained.
            for dayOffset in 1...6 {
                await clock.untilSleeping(1)
                clock.advance(byMs: dayMs)
                let removed = await iterator.next()
                #expect(removed == 0, "dayOffset \(dayOffset)")
                #expect(try rawRows(at: file, sql: "SELECT count(*) FROM audit") == [["1"]])
            }

            // Day 107: daily tick purges Day 100 row from SQLite.
            await clock.untilSleeping(1)
            clock.advance(byMs: dayMs)
            #expect(await iterator.next() == 1)
            #expect(try rawRows(at: file, sql: "SELECT count(*) FROM audit") == [["0"]])

            // Clock rollback during active tick loop does not stall future pruning.
            clock.setUTC(seconds: 50 * daySeconds)
            _ = try await audit.record(run: UUID(), outcome: .stopped, stage: .reading, elapsedMs: 1_200, errorCode: .interrupted)
            clock.setUTC(seconds: 57 * daySeconds - daySeconds) // Advance 1 tick from 56 -> 57
            await clock.untilSleeping(1)
            clock.advance(byMs: dayMs)
            #expect(await iterator.next() == 1)
            #expect(try rawRows(at: file, sql: "SELECT count(*) FROM audit") == [["0"]])

            ticker.cancel()
            await ticker.value
            continuation.finish()
            #expect(clock.sleeperCount == 0)
        }
    }

    @Test func explicitClearPreservesOtherTablesAndOutputs() async throws {
        try await fixture { id, file in
            let clock = ManualClock(startMs: 0, utcSeconds: 40 * daySeconds)
            let db = Database(fixtureID: id)
            let audit = Audit(database: db, clock: clock)

            _ = try await audit.record(run: UUID(), outcome: .verified, stage: .verified, elapsedMs: 300)
            _ = try await audit.record(run: UUID(), outcome: .failed, stage: .staging, elapsedMs: 1_500, errorCode: .io)

            _ = try await db.transaction { store in
                try store.statement("INSERT INTO projects VALUES (?, ?, 1)", [.id(UUID()), .blob(Data([1]))])
            }
            let outputSentinel = file.deletingLastPathComponent()
                .appendingPathComponent("Outputs/sentinel.txt")
            try Data("SENTINEL".utf8).write(to: outputSentinel)

            #expect(try await audit.clear() == 2)
            #expect(try await audit.entries().isEmpty)
            #expect(try await Audit(database: Database(fixtureID: id), clock: clock).entries().isEmpty)
            #expect(try rawRows(at: file, sql: "SELECT count(*) FROM projects") == [["1"]])
            #expect(try Data(contentsOf: outputSentinel) == Data("SENTINEL".utf8))
        }
    }
}
#endif
