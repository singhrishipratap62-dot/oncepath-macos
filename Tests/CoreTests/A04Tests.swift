import Core
import Foundation
import Testing

struct A04Tests {
    private func roundTrip<T: Codable & Equatable & Sendable>(_ value: T) throws {
        let bytes = try JSONEncoder().encode(value)
        let restored = try JSONDecoder().decode(T.self, from: bytes)
        #expect(restored == value)
    }

    @Test func identitiesAreRunScoped() throws {
        let run = RunKey(id: UUID(), epoch: .max)
        let earlier = RunKey(id: run.id, epoch: run.epoch - 1)
        let ref = EvidenceRef(run: run, id: UUID())
        #expect(ref != EvidenceRef(run: earlier, id: ref.id))
        #expect(run != RunKey(id: UUID(), epoch: run.epoch))
        try roundTrip(run)
        try roundTrip(ref)
        try roundTrip(Revision(rawValue: 0))
        try roundTrip(Revision(rawValue: .max))
        for mode in [Mode.teach, .doIt, .replay] {
            for kind in [InputKind.files, .window] {
                try roundTrip(Scope(run: run, projectID: UUID(), mode: mode, source: kind))
            }
        }
        try roundTrip(Grouping.section)
        try roundTrip(Grouping.source)
    }

    @Test func orderSurvivesDecoding() throws {
        let values: [Section] = [.question, .action, .blocker, .decision]
        let ordered = try #require(OrderedSections(values))
        try roundTrip(ordered)
        try roundTrip(#require(OrderedSections([.all])))
        let json = Data(#"["question","action","blocker","decision"]"#.utf8)
        let decoded = try JSONDecoder().decode(OrderedSections.self, from: json)
        #expect(decoded.values == values)
        #expect(ordered != OrderedSections(values.reversed()))
    }

    @Test func invalidSelectionsFailAtBothBoundaries() throws {
        let invalid: [[Section]] = [
            [], [.action, .action], [.decision, .question, .decision],
            [.all, .action], [.blocker, .all], [.all, .all],
            [.action, .decision, .blocker, .question, .all],
        ]
        for values in invalid {
            #expect(OrderedSections(values) == nil)
            let data = try JSONEncoder().encode(values)
            #expect(throws: DecodingError.self) {
                try JSONDecoder().decode(OrderedSections.self, from: data)
            }
        }
    }

    @Test func unknownCasesAndInvalidCountersFailClosed() {
        func reject<T: Decodable>(_ type: T.Type, _ json: String) {
            #expect(throws: DecodingError.self) {
                try JSONDecoder().decode(type, from: Data(json.utf8))
            }
        }
        reject(Mode.self, #""auto""#)
        reject(InputKind.self, #""display""#)
        reject(Grouping.self, #""default""#)
        reject(OrderedSections.self, #"["question","summary"]"#)
        reject(Revision.self, "-1")
        reject(Revision.self, "18446744073709551616")
    }

    @Test func boxesMayTouchEdges() throws {
        try roundTrip(#require(NormalizedRect(x: 0, y: 0, width: 1, height: 1)))
        try roundTrip(#require(NormalizedRect(x: 0.75, y: 0.5, width: 0.25, height: 0.5)))
    }

    @Test func invalidBoxesFailAtBothBoundaries() throws {
        let encoder = JSONEncoder()
        encoder.nonConformingFloatEncodingStrategy = .convertToString(
            positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan"
        )
        let decoder = JSONDecoder()
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(
            positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan"
        )
        let invalid: [(Double, Double)] = [
            (-0.1, 0.1), (0, 0), (0, -1), (1, 0.1), (0.8, 0.3),
            (0, 1.01), (.nan, 1), (0, .nan), (0, .infinity), (-.infinity, 1),
            (0.5, .leastNonzeroMagnitude), (.leastNonzeroMagnitude, 1),
        ]
        for (origin, length) in invalid {
            #expect(NormalizedRect(x: origin, y: 0, width: length, height: 1) == nil)
            #expect(NormalizedRect(x: 0, y: origin, width: 1, height: length) == nil)
            for box in [
                ["x": origin, "y": 0, "width": length, "height": 1],
                ["x": 0, "y": origin, "width": 1, "height": length],
            ] {
                let bytes = try encoder.encode(box)
                #expect(throws: DecodingError.self) {
                    try decoder.decode(NormalizedRect.self, from: bytes)
                }
            }
        }
    }
}
