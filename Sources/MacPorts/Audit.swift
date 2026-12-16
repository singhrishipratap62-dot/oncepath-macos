import Core
import Foundation

/// Persists redacted seven-day run outcomes with fail-closed allowlist validation.
actor Audit {
    enum Failure: Error, Equatable, Sendable {
        case invalidReason
        case invalidRecord
    }

    enum Outcome: String, Sendable, Equatable, Hashable, CaseIterable {
        case verified, guided, blocked, partial, stopped, failed, unknown
    }

    enum DurationBucket: Int64, Sendable, Equatable, Hashable, CaseIterable, Comparable {
        case under1s = 0
        case under5s = 1
        case under15s = 2
        case under60s = 3
        case under5m = 4
        case fiveMinutesOrMore = 5

        init(elapsedMs: UInt64) {
            switch elapsedMs {
            case ..<1_000: self = .under1s
            case 1_000..<5_000: self = .under5s
            case 5_000..<15_000: self = .under15s
            case 15_000..<60_000: self = .under60s
            case 60_000..<300_000: self = .under5m
            default: self = .fiveMinutesOrMore
            }
        }

        static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }

    struct Entry: Sendable, Hashable {
        let run: UUID
        let day: Int64
        let outcome: Outcome
        let stage: RunStage
        let durationBucket: DurationBucket
        let errorCode: Reason?

        init(
            run: UUID,
            day: Int64,
            outcome: Outcome,
            stage: RunStage,
            durationBucket: DurationBucket,
            errorCode: Reason? = nil
        ) throws(Failure) {
            if (outcome == .verified || outcome == .guided), errorCode != nil {
                throw Failure.invalidReason
            }
            self.run = run
            self.day = day
            self.outcome = outcome
            self.stage = stage
            self.durationBucket = durationBucket
            self.errorCode = errorCode
        }
    }

    static let retentionDays: Int64 = 7
    static let secondsPerDay: Int64 = 86_400
    static let dailyTickIntervalMs: UInt64 = 86_400_000

    private let database: Database
    private let clock: any RunClock

    init(database: Database, clock: any RunClock) {
        self.database = database
        self.clock = clock
    }

    /// Computes the UTC calendar day index using floor division.
    static func utcDay(from utcSeconds: Int64) -> Int64 {
        let (quotient, remainder) = utcSeconds.quotientAndRemainder(dividingBy: secondsPerDay)
        return remainder < 0 ? quotient - 1 : quotient
    }

    /// Returns the inclusive rolling seven-day UTC calendar window ending on the current UTC day.
    static func retentionWindow(utcSeconds: Int64) -> ClosedRange<Int64> {
        let today = utcDay(from: utcSeconds)
        let (cutoff, overflow) = today.subtractingReportingOverflow(retentionDays - 1)
        return (overflow ? Int64.min : cutoff)...today
    }

    /// Validates an optional raw reason code against the Core allowlist.
    static func validatedReason(_ raw: String?) throws(Failure) -> Reason? {
        guard let raw else { return nil }
        guard let reason = Reason(rawValue: raw) else { throw Failure.invalidReason }
        return reason
    }

    /// Prunes expired or future-dated rows on startup.
    @discardableResult
    func startup() async throws -> Int {
        try await prune()
    }

    /// Prunes rows outside the active seven-UTC-day window and returns the deleted row count.
    @discardableResult
    func prune() async throws -> Int {
        try Task.checkCancellation()
        return try await database.transaction { [clock] db in
            let window = Self.retentionWindow(utcSeconds: clock.utcSeconds())
            return try Self.purgeOutside(window, in: db)
        }
    }

    /// A duplicate must fail without overwriting the original or rolling back expiry.
    @discardableResult
    func record(
        run: UUID,
        outcome: Outcome,
        stage: RunStage,
        elapsedMs: UInt64,
        errorCode: Reason? = nil
    ) async throws -> Entry {
        try Task.checkCancellation()
        let result: Result<Entry?, Failure> = try await database.transaction { [clock] db in
            let window = Self.retentionWindow(utcSeconds: clock.utcSeconds())
            try Self.purgeOutside(window, in: db)
            let entry: Entry
            do throws(Failure) {
                entry = try Entry(
                    run: run, day: window.upperBound, outcome: outcome, stage: stage,
                    durationBucket: DurationBucket(elapsedMs: elapsedMs), errorCode: errorCode
                )
            } catch {
                return .failure(error)
            }
            try db.statement(
                """
                INSERT INTO audit (run, day, outcome, stage, durationBucket, errorCode)
                VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT(run) DO NOTHING
                """,
                [
                    .id(entry.run), .integer(entry.day), .text(entry.outcome.rawValue),
                    .text(entry.stage.rawValue), .integer(entry.durationBucket.rawValue),
                    entry.errorCode.map { .text($0.rawValue) } ?? .null
                ]
            )
            return .success(try Self.changedCount(in: db) == 1 ? entry : nil)
        }
        guard let inserted = try result.get() else { throw Database.Failure.statement }
        return inserted
    }

    /// Commit the purge even when a retained row cannot be decoded. No raw
    /// columns cross the database actor boundary.
    private func read(_ run: UUID?) async throws -> [Entry] {
        try Task.checkCancellation()
        let result: Result<[Entry], any Error> = try await database.transaction { [clock] db in
            let window = Self.retentionWindow(utcSeconds: clock.utcSeconds())
            try Self.purgeOutside(window, in: db)
            do {
                let rows: [[Database.Value]]
                if let run {
                    rows = try db.statement(
                        "SELECT run, day, outcome, stage, durationBucket, errorCode FROM audit WHERE run = ?",
                        [.id(run)]
                    )
                } else {
                    rows = try db.statement(
                        "SELECT run, day, outcome, stage, durationBucket, errorCode FROM audit ORDER BY day DESC, run ASC"
                    )
                }
                return .success(try rows.map { try Self.decodeEntry($0, window: window) })
            } catch {
                return .failure(error)
            }
        }
        return try result.get()
    }

    func entries() async throws -> [Entry] {
        try await read(nil)
    }

    func entry(for run: UUID) async throws -> Entry? {
        try await read(run).first
    }

    /// Explicitly removes all audit rows and returns the deleted count.
    @discardableResult
    func clear() async throws -> Int {
        try Task.checkCancellation()
        return try await database.transaction { db in
            try db.statement("DELETE FROM audit")
            return try Self.changedCount(in: db)
        }
    }

    /// Runs the 24-hour monotonic purge tick until cancelled.
    nonisolated func runDailyTick(
        onTick: (@Sendable (Result<Int, any Error>) -> Void)? = nil
    ) async {
        while !Task.isCancelled {
            let now = clock.nowMs()
            let (deadline, overflow) = now.addingReportingOverflow(Self.dailyTickIntervalMs)
            guard !overflow else { return }
            do {
                try await clock.sleep(untilMs: deadline)
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            do {
                let removed = try await prune()
                onTick?(.success(removed))
            } catch is CancellationError {
                return
            } catch {
                onTick?(.failure(error))
            }
        }
    }

    @discardableResult
    private static func purgeOutside(_ window: ClosedRange<Int64>, in db: isolated Database) throws -> Int {
        try db.statement(
            "DELETE FROM audit WHERE day < ? OR day > ?",
            [.integer(window.lowerBound), .integer(window.upperBound)]
        )
        return try changedCount(in: db)
    }

    private static func changedCount(in db: isolated Database) throws -> Int {
        let rows = try db.statement("SELECT changes()")
        guard case .integer(let count) = rows.first?.first else {
            throw Failure.invalidRecord
        }
        return Int(count)
    }

    private static func decodeEntry(_ row: [Database.Value], window: ClosedRange<Int64>) throws(Failure) -> Entry {
        guard row.count == 6,
              case .integer(let day) = row[1],
              window.contains(day),
              case .text(let outcomeRaw) = row[2],
              let outcome = Outcome(rawValue: outcomeRaw),
              case .text(let stageRaw) = row[3],
              let stage = RunStage(rawValue: stageRaw),
              case .integer(let bucketRaw) = row[4],
              let durationBucket = DurationBucket(rawValue: bucketRaw)
        else {
            throw Failure.invalidRecord
        }
        let run = try decodeUUID(row[0])
        let errorCode: Reason?
        switch row[5] {
        case .null: errorCode = nil
        case .text(let raw): errorCode = try validatedReason(raw)
        default: throw Failure.invalidRecord
        }
        return try Entry(
            run: run,
            day: day,
            outcome: outcome,
            stage: stage,
            durationBucket: durationBucket,
            errorCode: errorCode
        )
    }

    private static func decodeUUID(_ value: Database.Value) throws(Failure) -> UUID {
        guard case .blob(let bytes) = value, bytes.count == 16 else {
            throw Failure.invalidRecord
        }
        let raw = bytes.withUnsafeBytes { $0.loadUnaligned(as: uuid_t.self) }
        return UUID(uuid: raw)
    }
}
