import Foundation

public struct RunKey: Hashable, Codable, Sendable {
    public let id: UUID
    public let epoch: UInt64

    public init(id: UUID, epoch: UInt64) {
        self.id = id
        self.epoch = epoch
    }
}

public enum Mode: String, Codable, Sendable {
    case teach, doIt, replay
}

public enum InputKind: String, Codable, Sendable {
    case files, window
}

/// Context for a policy decision. A session-only project also has an opaque ID.
/// A decoded scope never establishes a grant.
public struct Scope: Hashable, Codable, Sendable {
    public let run: RunKey
    public let projectID: UUID
    public let mode: Mode
    public let source: InputKind

    public init(run: RunKey, projectID: UUID, mode: Mode, source: InputKind) {
        self.run = run
        self.projectID = projectID
        self.mode = mode
        self.source = source
    }
}

/// Identity only. The input port owns the corresponding image for this run.
public struct EvidenceRef: Hashable, Codable, Sendable {
    public let run: RunKey
    public let id: UUID

    public init(run: RunKey, id: UUID) {
        self.run = run
        self.id = id
    }
}

public struct Revision: RawRepresentable, Hashable, Codable, Sendable {
    public let rawValue: UInt64

    public init(rawValue: UInt64) {
        self.rawValue = rawValue
    }
}

public enum Grouping: String, Codable, Sendable {
    case section, source
}

public enum Section: String, Codable, Sendable {
    case decision, action, blocker, question, all
}

/// Encoded as an array in the user's requested order. Never sort or deduplicate.
public struct OrderedSections: Hashable, Codable, Sendable {
    public let values: [Section]

    public init?(_ values: [Section]) {
        guard (1...4).contains(values.count),
              !values.contains(.all) || values.count == 1,
              Set(values).count == values.count else { return nil }
        self.values = values
    }

    public init(from decoder: any Decoder) throws {
        var container = try decoder.unkeyedContainer()
        var values: [Section] = []
        while !container.isAtEnd && values.count < 4 {
            values.append(try container.decode(Section.self))
        }
        guard container.isAtEnd, let sections = Self(values) else {
            throw DecodingError.dataCorruptedError(
                in: container, debugDescription: "Expected distinct sections or all alone."
            )
        }
        self = sections
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.unkeyedContainer()
        try container.encode(contentsOf: values)
    }
}

/// A nonempty box in normalized, oriented image coordinates.
public struct NormalizedRect: Hashable, Codable, Sendable {
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double

    public init?(x: Double, y: Double, width: Double, height: Double) {
        guard Self.validAxis(x, width), Self.validAxis(y, height) else { return nil }
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    private static func validAxis(_ origin: Double, _ length: Double) -> Bool {
        guard origin.isFinite, length.isFinite, origin >= 0, length > 0 else { return false }
        let end = origin + length
        return end > origin && end <= 1 && (length < 1 || origin == 0)
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard let rect = try Self(
            x: container.decode(Double.self, forKey: .x),
            y: container.decode(Double.self, forKey: .y),
            width: container.decode(Double.self, forKey: .width),
            height: container.decode(Double.self, forKey: .height)
        ) else {
            throw DecodingError.dataCorrupted(.init(
                codingPath: decoder.codingPath, debugDescription: "Invalid normalized rectangle."
            ))
        }
        self = rect
    }
}
