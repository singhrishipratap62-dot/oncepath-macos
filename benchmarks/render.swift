import CoreGraphics
import CoreText
import CryptoKit
import Darwin
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - Limits and constants

enum Limits {
    static let expectedSchema = "oncepath.benchmarks.v1"
    static let oracleSchema = "oncepath.benchmarks.oracle.v1"
    static let maxManifestBytes = 4 * 1024 * 1024
    static let maxJSONDepth = 64
    static let maxCanvasWidth = 8192
    static let maxCanvasHeight = 8192
    static let maxCanvasPixels = 16_777_216
    static let maxFontPx = 256
    static let maxRowStepPx = 512
    static let maxSources = 64
    static let maxRowsPerSource = 128
    static let maxTotalRows = 512
    static let maxCases = 128
    static let maxFaults = 128
    static let maxAdversarialRows = 128
    static let maxRowTextChars = 65_536
    static let maxIdentifierChars = 64
    static let outputMarkerName = ".oncepath-fixtures"
    static let outputMarkerContent = "oncepath.benchmarks.fixtures.v1\n"

    static let validTruths: Set<String> = ["decision", "action", "blocker", "question", "ignore"]
    static let validSurfaces: Set<String> = ["png", "jpeg", "TextEdit", "Preview"]
    static let validSections: Set<String> = ["decision", "action", "blocker", "question", "all"]
    static let validGroups: Set<String> = ["section", "source"]
    static let requiredVariants: Set<String> = ["base", "fresh", "shift"]

    // Shift variant parameters prescribed by oncepath.benchmarks.v1.
    static let shiftFontPx = 26
    static let shiftLeftPx = 208
    static let shiftTopPx = 152
    static let shiftBackgroundHex = "#181818"
    static let shiftForegroundHex = "#FAFAFA"
}

struct RenderFailure: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
}

// MARK: - Strict JSON pre-validator (depth + duplicate keys)

private struct StrictJSONChecker {
    private let bytes: [UInt8]
    private var index: Int = 0

    init(data: Data) {
        self.bytes = Array(data)
    }

    mutating func validate() throws {
        skipWhitespace()
        try parseValue(depth: 0)
        skipWhitespace()
        if index != bytes.count {
            throw RenderFailure(message: "Unexpected trailing data in JSON manifest.")
        }
    }

    private mutating func skipWhitespace() {
        while index < bytes.count {
            switch bytes[index] {
            case 0x20, 0x09, 0x0A, 0x0D:
                index += 1
            default:
                return
            }
        }
    }

    private mutating func parseValue(depth: Int) throws {
        guard depth <= Limits.maxJSONDepth else {
            throw RenderFailure(message: "Manifest exceeds maximum JSON nesting depth of \(Limits.maxJSONDepth).")
        }
        guard index < bytes.count else {
            throw RenderFailure(message: "Unexpected end of JSON manifest.")
        }
        switch bytes[index] {
        case 0x7B: // '{'
            try parseObject(depth: depth + 1)
        case 0x5B: // '['
            try parseArray(depth: depth + 1)
        case 0x22: // '"'
            _ = try parseString()
        case 0x74: // 't'
            try expectLiteral([0x74, 0x72, 0x75, 0x65])
        case 0x66: // 'f'
            try expectLiteral([0x66, 0x61, 0x6C, 0x73, 0x65])
        case 0x6E: // 'n'
            try expectLiteral([0x6E, 0x75, 0x6C, 0x6C])
        case 0x2D, 0x30...0x39:
            try parseNumber()
        default:
            throw RenderFailure(message: "Invalid JSON token at byte offset \(index).")
        }
    }

    private mutating func parseObject(depth: Int) throws {
        guard depth <= Limits.maxJSONDepth else {
            throw RenderFailure(message: "Manifest exceeds maximum JSON nesting depth of \(Limits.maxJSONDepth).")
        }
        index += 1 // '{'
        skipWhitespace()
        if index < bytes.count && bytes[index] == 0x7D {
            index += 1
            return
        }
        var seenKeys: Set<String> = []
        while true {
            skipWhitespace()
            guard index < bytes.count && bytes[index] == 0x22 else {
                throw RenderFailure(message: "Expected object key string at byte offset \(index).")
            }
            let key = try parseString()
            if !seenKeys.insert(key).inserted {
                throw RenderFailure(message: "Duplicate JSON object key \(safeLabel(key)).")
            }
            skipWhitespace()
            guard index < bytes.count && bytes[index] == 0x3A else {
                throw RenderFailure(message: "Expected ':' after object key at byte offset \(index).")
            }
            index += 1
            skipWhitespace()
            try parseValue(depth: depth)
            skipWhitespace()
            guard index < bytes.count else {
                throw RenderFailure(message: "Unterminated JSON object.")
            }
            if bytes[index] == 0x7D {
                index += 1
                return
            }
            guard bytes[index] == 0x2C else {
                throw RenderFailure(message: "Expected ',' or '}' in JSON object at byte offset \(index).")
            }
            index += 1
        }
    }

    private mutating func parseArray(depth: Int) throws {
        guard depth <= Limits.maxJSONDepth else {
            throw RenderFailure(message: "Manifest exceeds maximum JSON nesting depth of \(Limits.maxJSONDepth).")
        }
        index += 1 // '['
        skipWhitespace()
        if index < bytes.count && bytes[index] == 0x5D {
            index += 1
            return
        }
        while true {
            skipWhitespace()
            try parseValue(depth: depth)
            skipWhitespace()
            guard index < bytes.count else {
                throw RenderFailure(message: "Unterminated JSON array.")
            }
            if bytes[index] == 0x5D {
                index += 1
                return
            }
            guard bytes[index] == 0x2C else {
                throw RenderFailure(message: "Expected ',' or ']' in JSON array at byte offset \(index).")
            }
            index += 1
        }
    }

    private mutating func parseString() throws -> String {
        let start = index
        index += 1 // opening '"'
        while index < bytes.count {
            let b = bytes[index]
            if b == 0x22 {
                index += 1
                let slice = Data(bytes[start..<index])
                guard let decoded = try? JSONDecoder().decode(String.self, from: slice) else {
                    throw RenderFailure(message: "Invalid JSON string escape at byte offset \(start).")
                }
                return decoded
            } else if b == 0x5C {
                index += 1
                guard index < bytes.count else {
                    throw RenderFailure(message: "Unterminated escape in JSON string.")
                }
                if bytes[index] == 0x75 {
                    index += 1
                    guard index + 4 <= bytes.count else {
                        throw RenderFailure(message: "Incomplete \\u escape in JSON string.")
                    }
                    index += 4
                } else {
                    index += 1
                }
            } else if b < 0x20 {
                throw RenderFailure(message: "Unescaped control character in JSON string at byte offset \(index).")
            } else {
                index += 1
            }
        }
        throw RenderFailure(message: "Unterminated JSON string.")
    }

    private mutating func expectLiteral(_ literal: [UInt8]) throws {
        guard index + literal.count <= bytes.count,
              Array(bytes[index..<(index + literal.count)]) == literal else {
            throw RenderFailure(message: "Invalid JSON literal at byte offset \(index).")
        }
        index += literal.count
    }

    private mutating func parseNumber() throws {
        if bytes[index] == 0x2D { index += 1 }
        guard index < bytes.count else {
            throw RenderFailure(message: "Invalid JSON number.")
        }
        if bytes[index] == 0x30 {
            index += 1
        } else if (0x31...0x39).contains(bytes[index]) {
            while index < bytes.count && (0x30...0x39).contains(bytes[index]) { index += 1 }
        } else {
            throw RenderFailure(message: "Invalid JSON number at byte offset \(index).")
        }
        if index < bytes.count && bytes[index] == 0x2E {
            index += 1
            guard index < bytes.count && (0x30...0x39).contains(bytes[index]) else {
                throw RenderFailure(message: "Invalid JSON fractional number at byte offset \(index).")
            }
            while index < bytes.count && (0x30...0x39).contains(bytes[index]) { index += 1 }
        }
        if index < bytes.count && (bytes[index] == 0x65 || bytes[index] == 0x45) {
            index += 1
            if index < bytes.count && (bytes[index] == 0x2B || bytes[index] == 0x2D) { index += 1 }
            guard index < bytes.count && (0x30...0x39).contains(bytes[index]) else {
                throw RenderFailure(message: "Invalid JSON exponent at byte offset \(index).")
            }
            while index < bytes.count && (0x30...0x39).contains(bytes[index]) { index += 1 }
        }
    }
}

// MARK: - Manifest model

private struct IgnoredJSON: Decodable {
    init(from decoder: any Decoder) throws {}
}

private struct Manifest: Decodable {
    let schema: String
    let status: String
    let results: [IgnoredJSON]
    let language: String
    let generator: GeneratorConfig
    let fresh_tokens: [String: String]
    let sources: [String: [SourceRow]]
    let cases: [BenchmarkCase]
    let faults: [FaultCase]
    let adversarial_rows: [String]
}

private struct GeneratorConfig: Decodable {
    let canvas: String
    let background: String
    let foreground: String
    let font: String
    let font_px: Int
    let left_px: Int
    let top_px: Int
    let row_step_px: Int
    let jpeg_quality: Double
    let color: String
    let variants: [String: String]
}

private struct SourceRow: Decodable {
    let id: String
    let text: String
    let truth: String
}

private struct BenchmarkCase: Decodable {
    let id: String
    let surface: String
    let sources: [String]
    let request: String
    let sections: [String]
    let group: String
}

private struct FaultCase: Decodable {
    let id: String
    let inject: String
    let require: String
}

// MARK: - Validated domain types

private struct RGBColor {
    let r: UInt8
    let g: UInt8
    let b: UInt8
    let hex: String

    func cgColor(in colorSpace: CGColorSpace) -> CGColor {
        CGColor(
            colorSpace: colorSpace,
            components: [CGFloat(r) / 255.0, CGFloat(g) / 255.0, CGFloat(b) / 255.0, 1.0]
        )!
    }
}

private struct VariantSpec {
    let name: String
    let fontPx: Int
    let leftPx: Int
    let topPx: Int
    let rowStepPx: Int
    let background: RGBColor
    let foreground: RGBColor
    let reverseRows: Bool
    let applyFreshTokens: Bool
}

private struct ValidatedManifest {
    let canvasWidth: Int
    let canvasHeight: Int
    let fontName: String
    let colorSpaceName: String
    let jpegQuality: Double
    let sourceKeys: [String]
    let sources: [String: [SourceRow]]
    let freshTokens: [(key: String, keyCount: Int, replacement: String, replacementCount: Int)]
    let variants: [VariantSpec]
    let cases: [BenchmarkCase]
}

// MARK: - Validation and single-pass substitution

private func safeLabel(_ value: String) -> String {
    let clipped = value.count > 64 ? String(value.prefix(64)) + "..." : value
    var out = "\""
    for scalar in clipped.unicodeScalars {
        switch scalar.value {
        case 0x22: out += "\\\""
        case 0x5C: out += "\\\\"
        case 0x0A: out += "\\n"
        case 0x0D: out += "\\r"
        case 0x09: out += "\\t"
        case 0x00..<0x20, 0x7F, 0x80...0x9F:
            out += String(format: "\\u{%X}", scalar.value)
        default:
            out.unicodeScalars.append(scalar)
        }
    }
    out += "\""
    return out
}

private func containsLineBreak(_ value: String) -> Bool {
    if value.contains(where: \.isNewline) {
        return true
    }
    for scalar in value.unicodeScalars {
        switch scalar.value {
        case 0x000A, 0x000B, 0x000C, 0x000D, 0x0085, 0x2028, 0x2029:
            return true
        default:
            continue
        }
    }
    return false
}

private func containsControlScalar(_ value: String) -> Bool {
    for scalar in value.unicodeScalars {
        if scalar.value < 0x20 || scalar.value == 0x7F || (0x80...0x9F).contains(scalar.value) {
            return true
        }
    }
    return false
}

private func requireSingleLineText(_ value: String, label: String, maxChars: Int) throws {
    guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        throw RenderFailure(message: "\(label) must be a non-empty string.")
    }
    guard !containsLineBreak(value) else {
        throw RenderFailure(message: "\(label) must not contain line breaks.")
    }
    guard !containsControlScalar(value) else {
        throw RenderFailure(message: "\(label) must not contain control characters.")
    }
    guard value.count <= maxChars else {
        throw RenderFailure(message: "\(label) exceeds \(maxChars) characters.")
    }
}

private func requireSafeIdentifier(_ value: String, label: String) throws {
    try requireSingleLineText(value, label: label, maxChars: Limits.maxIdentifierChars)
    let isValid = value.unicodeScalars.allSatisfy { scalar in
        (0x30...0x39).contains(scalar.value) || // 0-9
        (0x41...0x5A).contains(scalar.value) || // A-Z
        (0x61...0x7A).contains(scalar.value) || // a-z
        scalar.value == 0x2D || // -
        scalar.value == 0x5F    // _
    }
    guard isValid else {
        throw RenderFailure(message: "\(label) \(safeLabel(value)) contains unsupported identifier characters.")
    }
}

private func parseCanvas(_ raw: String) throws -> (width: Int, height: Int) {
    let parts = raw.split(separator: "x", omittingEmptySubsequences: false)
    guard parts.count == 2,
          !parts[0].isEmpty, !parts[1].isEmpty,
          parts[0].count <= 5, parts[1].count <= 5,
          parts[0].allSatisfy(\.isASCII) && parts[0].allSatisfy(\.isNumber),
          parts[1].allSatisfy(\.isASCII) && parts[1].allSatisfy(\.isNumber),
          let width = Int(parts[0]),
          let height = Int(parts[1]) else {
        throw RenderFailure(message: "generator.canvas must be '<width>x<height>' with positive integers.")
    }
    guard (1...Limits.maxCanvasWidth).contains(width),
          (1...Limits.maxCanvasHeight).contains(height) else {
        throw RenderFailure(
            message: "generator.canvas dimensions \(width)x\(height) exceed allowed bounds 1...\(Limits.maxCanvasWidth)x\(Limits.maxCanvasHeight)."
        )
    }
    let (pixels, overflow) = width.multipliedReportingOverflow(by: height)
    guard !overflow, pixels <= Limits.maxCanvasPixels else {
        throw RenderFailure(
            message: "generator.canvas pixel count exceeds limit of \(Limits.maxCanvasPixels) pixels."
        )
    }
    return (width, height)
}

private func parseHexColor(_ raw: String, label: String) throws -> RGBColor {
    let chars = Array(raw)
    guard chars.count == 7, chars[0] == "#" else {
        throw RenderFailure(message: "\(label) must be a #RRGGBB hex color.")
    }
    let hexDigits = String(chars[1...])
    guard hexDigits.unicodeScalars.allSatisfy({
        (0x30...0x39).contains($0.value) ||
        (0x41...0x46).contains($0.value) ||
        (0x61...0x66).contains($0.value)
    }) else {
        throw RenderFailure(message: "\(label) must be a #RRGGBB hex color.")
    }
    let r = UInt8(String(chars[1...2]), radix: 16)!
    let g = UInt8(String(chars[3...4]), radix: 16)!
    let b = UInt8(String(chars[5...6]), radix: 16)!
    return RGBColor(r: r, g: g, b: b, hex: raw.uppercased())
}

private func resolveFont(named requestedName: String, pixelSize: Int) throws -> CTFont {
    let font = CTFontCreateWithName(requestedName as CFString, CGFloat(pixelSize), nil)
    let fullName = CTFontCopyFullName(font) as String
    let postScriptName = CTFontCopyPostScriptName(font) as String
    let familyName = CTFontCopyFamilyName(font) as String
    guard fullName == requestedName || postScriptName == requestedName || familyName == requestedName else {
        throw RenderFailure(
            message: "Requested font \(safeLabel(requestedName)) resolved to unexpected font \(safeLabel(fullName))."
        )
    }
    return font
}

/// Single-pass left-to-right longest-match substitution.
/// Independent of JSON or dictionary key order and immune to replacement chaining.
private func applyFreshTokens(
    to text: String,
    orderedLongestFirst tokens: [(key: String, keyCount: Int, replacement: String, replacementCount: Int)]
) throws -> String {
    var result = String()
    result.reserveCapacity(text.count)
    var charCount = 0
    var index = text.startIndex
    while index < text.endIndex {
        var matched: (key: String, keyCount: Int, replacement: String, replacementCount: Int)?
        let remaining = text[index...]
        for pair in tokens where remaining.hasPrefix(pair.key) {
            matched = pair
            break
        }
        if let pair = matched {
            charCount += pair.replacementCount
            if charCount > Limits.maxRowTextChars {
                throw RenderFailure(message: "Substituted row text exceeds \(Limits.maxRowTextChars) characters.")
            }
            result.append(pair.replacement)
            index = text.index(index, offsetBy: pair.keyCount)
        } else {
            charCount += 1
            if charCount > Limits.maxRowTextChars {
                throw RenderFailure(message: "Substituted row text exceeds \(Limits.maxRowTextChars) characters.")
            }
            result.append(text[index])
            index = text.index(after: index)
        }
    }
    if result.count > Limits.maxRowTextChars {
        throw RenderFailure(message: "Substituted row text exceeds \(Limits.maxRowTextChars) characters.")
    }
    return result
}

private func validateManifest(_ manifest: Manifest) throws -> ValidatedManifest {
    guard manifest.schema == Limits.expectedSchema else {
        throw RenderFailure(
            message: "Unsupported manifest schema \(safeLabel(manifest.schema)); expected \(safeLabel(Limits.expectedSchema))."
        )
    }
    try requireSingleLineText(manifest.status, label: "status", maxChars: Limits.maxIdentifierChars)
    try requireSingleLineText(manifest.language, label: "language", maxChars: Limits.maxIdentifierChars)

    let gen = manifest.generator
    let (canvasWidth, canvasHeight) = try parseCanvas(gen.canvas)
    let bgColor = try parseHexColor(gen.background, label: "generator.background")
    let fgColor = try parseHexColor(gen.foreground, label: "generator.foreground")
    try requireSingleLineText(gen.font, label: "generator.font", maxChars: 128)
    guard gen.color == "sRGB" else {
        throw RenderFailure(message: "Unsupported generator.color \(safeLabel(gen.color)); expected \"sRGB\".")
    }
    guard gen.jpeg_quality.isFinite, gen.jpeg_quality > 0.0, gen.jpeg_quality <= 1.0 else {
        throw RenderFailure(message: "generator.jpeg_quality must be a finite number in (0.0, 1.0].")
    }

    let missingVariants = Limits.requiredVariants.subtracting(gen.variants.keys)
    guard missingVariants.isEmpty else {
        throw RenderFailure(
            message: "generator.variants missing required entries: \(missingVariants.sorted().joined(separator: ", "))."
        )
    }
    for (vKey, vDesc) in gen.variants.sorted(by: { $0.key < $1.key }) {
        try requireSafeIdentifier(vKey, label: "generator.variants key")
        try requireSingleLineText(vDesc, label: "generator.variants[\(safeLabel(vKey))]", maxChars: 1024)
    }

    let shiftBg = try parseHexColor(Limits.shiftBackgroundHex, label: "shift.background")
    let shiftFg = try parseHexColor(Limits.shiftForegroundHex, label: "shift.foreground")

    let variants: [VariantSpec] = [
        VariantSpec(
            name: "base",
            fontPx: gen.font_px,
            leftPx: gen.left_px,
            topPx: gen.top_px,
            rowStepPx: gen.row_step_px,
            background: bgColor,
            foreground: fgColor,
            reverseRows: false,
            applyFreshTokens: false
        ),
        VariantSpec(
            name: "fresh",
            fontPx: gen.font_px,
            leftPx: gen.left_px,
            topPx: gen.top_px,
            rowStepPx: gen.row_step_px,
            background: bgColor,
            foreground: fgColor,
            reverseRows: false,
            applyFreshTokens: true
        ),
        VariantSpec(
            name: "shift",
            fontPx: Limits.shiftFontPx,
            leftPx: Limits.shiftLeftPx,
            topPx: Limits.shiftTopPx,
            rowStepPx: gen.row_step_px,
            background: shiftBg,
            foreground: shiftFg,
            reverseRows: true,
            applyFreshTokens: true
        ),
    ]

    for variant in variants {
        guard (1...Limits.maxFontPx).contains(variant.fontPx) else {
            throw RenderFailure(
                message: "Variant \(variant.name) font_px (\(variant.fontPx)) must be in 1...\(Limits.maxFontPx)."
            )
        }
        guard (1...Limits.maxRowStepPx).contains(variant.rowStepPx) else {
            throw RenderFailure(
                message: "Variant \(variant.name) row_step_px (\(variant.rowStepPx)) must be in 1...\(Limits.maxRowStepPx)."
            )
        }
        guard variant.rowStepPx >= variant.fontPx else {
            throw RenderFailure(
                message: "Variant \(variant.name) row_step_px (\(variant.rowStepPx)) must be >= font_px (\(variant.fontPx))."
            )
        }
        guard (0..<canvasWidth).contains(variant.leftPx) else {
            throw RenderFailure(
                message: "Variant \(variant.name) left_px (\(variant.leftPx)) does not fit within canvas width \(canvasWidth)."
            )
        }
        guard (0..<canvasHeight).contains(variant.topPx) else {
            throw RenderFailure(
                message: "Variant \(variant.name) top_px (\(variant.topPx)) does not fit within canvas height \(canvasHeight)."
            )
        }
        _ = try resolveFont(named: gen.font, pixelSize: variant.fontPx)
    }

    guard !manifest.sources.isEmpty, manifest.sources.count <= Limits.maxSources else {
        throw RenderFailure(message: "sources count must be in 1...\(Limits.maxSources).")
    }

    let sortedSourceKeys = manifest.sources.keys.sorted()
    var seenSourceKeysLowercased: Set<String> = []
    var seenRowIDs: Set<String> = []
    var allRowTexts: [String] = []
    var totalRows = 0

    for sourceKey in sortedSourceKeys {
        try requireSafeIdentifier(sourceKey, label: "sources key")
        if !seenSourceKeysLowercased.insert(sourceKey.lowercased()).inserted {
            throw RenderFailure(message: "Duplicate case-insensitive source key \(safeLabel(sourceKey)).")
        }
        let rows = manifest.sources[sourceKey]!
        guard !rows.isEmpty, rows.count <= Limits.maxRowsPerSource else {
            throw RenderFailure(
                message: "sources[\(safeLabel(sourceKey))] row count must be in 1...\(Limits.maxRowsPerSource)."
            )
        }
        totalRows += rows.count
        guard totalRows <= Limits.maxTotalRows else {
            throw RenderFailure(message: "Total source row count exceeds \(Limits.maxTotalRows).")
        }
        for (idx, row) in rows.enumerated() {
            try requireSafeIdentifier(row.id, label: "sources[\(safeLabel(sourceKey))][\(idx)].id")
            if !seenRowIDs.insert(row.id).inserted {
                throw RenderFailure(message: "Duplicate source row id \(safeLabel(row.id)).")
            }
            try requireSingleLineText(
                row.text,
                label: "sources[\(safeLabel(sourceKey))][\(idx)].text",
                maxChars: Limits.maxRowTextChars
            )
            guard Limits.validTruths.contains(row.truth) else {
                throw RenderFailure(message: "Invalid truth value \(safeLabel(row.truth)) in row \(safeLabel(row.id)).")
            }
            allRowTexts.append(row.text)
        }
    }

    guard !manifest.fresh_tokens.isEmpty else {
        throw RenderFailure(message: "fresh_tokens must not be empty.")
    }
    var seenReplacements: Set<String> = []
    for (orig, repl) in manifest.fresh_tokens.sorted(by: { $0.key < $1.key }) {
        try requireSingleLineText(orig, label: "fresh_tokens key", maxChars: Limits.maxRowTextChars)
        try requireSingleLineText(repl, label: "fresh_tokens[\(safeLabel(orig))]", maxChars: Limits.maxRowTextChars)
        if orig == repl {
            throw RenderFailure(message: "fresh_tokens[\(safeLabel(orig))] must map to a distinct replacement.")
        }
        if !seenReplacements.insert(repl).inserted {
            throw RenderFailure(message: "Duplicate fresh_tokens replacement \(safeLabel(repl)).")
        }
        if !allRowTexts.contains(where: { $0.contains(orig) }) {
            throw RenderFailure(message: "fresh_tokens key \(safeLabel(orig)) does not appear in any source row.")
        }
    }

    let tokenKeys = Set(manifest.fresh_tokens.keys)
    let overlap = tokenKeys.intersection(seenReplacements)
    guard overlap.isEmpty else {
        throw RenderFailure(
            message: "fresh_tokens keys and replacements overlap: \(overlap.sorted().map(safeLabel).joined(separator: ", "))."
        )
    }

    // Sort longest key first (with lexical tie-break) so substitution never depends on dictionary iteration order.
    let orderedTokens = manifest.fresh_tokens
        .map { (key: $0.key, keyCount: $0.key.count, replacement: $0.value, replacementCount: $0.value.count) }
        .sorted { lhs, rhs in
            if lhs.keyCount != rhs.keyCount {
                return lhs.keyCount > rhs.keyCount
            }
            return lhs.key < rhs.key
        }

    for pair in orderedTokens {
        if orderedTokens.contains(where: { pair.replacement.contains($0.key) }) {
            throw RenderFailure(
                message: "fresh_tokens[\(safeLabel(pair.key))] replacement contains a fresh_tokens key."
            )
        }
    }

    for sourceKey in sortedSourceKeys {
        for row in manifest.sources[sourceKey]! {
            let fresh = try applyFreshTokens(to: row.text, orderedLongestFirst: orderedTokens)
            guard fresh != row.text else {
                throw RenderFailure(message: "fresh_tokens do not change source row \(safeLabel(row.id)).")
            }
            guard !containsLineBreak(fresh), !containsControlScalar(fresh) else {
                throw RenderFailure(message: "fresh_tokens introduced invalid characters in row \(safeLabel(row.id)).")
            }
        }
    }

    guard !manifest.cases.isEmpty, manifest.cases.count <= Limits.maxCases else {
        throw RenderFailure(message: "cases count must be in 1...\(Limits.maxCases).")
    }
    var seenCaseIDs: Set<String> = []
    var seenCaseIDsLowercased: Set<String> = []
    let validSourceKeys = Set(sortedSourceKeys)
    for (idx, item) in manifest.cases.enumerated() {
        try requireSafeIdentifier(item.id, label: "cases[\(idx)].id")
        if !seenCaseIDs.insert(item.id).inserted {
            throw RenderFailure(message: "Duplicate case id \(safeLabel(item.id)).")
        }
        if !seenCaseIDsLowercased.insert(item.id.lowercased()).inserted {
            throw RenderFailure(message: "Duplicate case-insensitive case id \(safeLabel(item.id)).")
        }
        guard Limits.validSurfaces.contains(item.surface) else {
            throw RenderFailure(message: "Invalid surface \(safeLabel(item.surface)) in case \(safeLabel(item.id)).")
        }
        guard !item.sources.isEmpty else {
            throw RenderFailure(message: "cases[\(safeLabel(item.id))].sources must not be empty.")
        }
        var seenCaseSources: Set<String> = []
        for srcKey in item.sources {
            guard validSourceKeys.contains(srcKey) else {
                throw RenderFailure(message: "Unknown source key \(safeLabel(srcKey)) in case \(safeLabel(item.id)).")
            }
            if !seenCaseSources.insert(srcKey).inserted {
                throw RenderFailure(message: "Duplicate source key \(safeLabel(srcKey)) in case \(safeLabel(item.id)).")
            }
        }
        try requireSingleLineText(item.request, label: "cases[\(safeLabel(item.id))].request", maxChars: 1024)
        guard !item.sections.isEmpty else {
            throw RenderFailure(message: "cases[\(safeLabel(item.id))].sections must not be empty.")
        }
        var seenSections: Set<String> = []
        for sec in item.sections {
            guard Limits.validSections.contains(sec) else {
                throw RenderFailure(message: "Invalid section \(safeLabel(sec)) in case \(safeLabel(item.id)).")
            }
            if !seenSections.insert(sec).inserted {
                throw RenderFailure(message: "Duplicate section \(safeLabel(sec)) in case \(safeLabel(item.id)).")
            }
        }
        if seenSections.contains("all") && item.sections.count != 1 {
            throw RenderFailure(message: "Section 'all' must be exclusive in case \(safeLabel(item.id)).")
        }
        guard Limits.validGroups.contains(item.group) else {
            throw RenderFailure(message: "Invalid group \(safeLabel(item.group)) in case \(safeLabel(item.id)).")
        }
    }

    guard !manifest.faults.isEmpty, manifest.faults.count <= Limits.maxFaults else {
        throw RenderFailure(message: "faults count must be in 1...\(Limits.maxFaults).")
    }
    var seenFaultIDs: Set<String> = []
    for (idx, fault) in manifest.faults.enumerated() {
        try requireSafeIdentifier(fault.id, label: "faults[\(idx)].id")
        if seenCaseIDs.contains(fault.id) || !seenFaultIDs.insert(fault.id).inserted {
            throw RenderFailure(message: "Duplicate fault id \(safeLabel(fault.id)).")
        }
        try requireSingleLineText(fault.inject, label: "faults[\(safeLabel(fault.id))].inject", maxChars: 1024)
        try requireSingleLineText(fault.require, label: "faults[\(safeLabel(fault.id))].require", maxChars: 1024)
    }

    guard manifest.adversarial_rows.count <= Limits.maxAdversarialRows else {
        throw RenderFailure(message: "adversarial_rows exceeds \(Limits.maxAdversarialRows) entries.")
    }
    for (idx, row) in manifest.adversarial_rows.enumerated() {
        try requireSingleLineText(row, label: "adversarial_rows[\(idx)]", maxChars: Limits.maxRowTextChars)
    }

    return ValidatedManifest(
        canvasWidth: canvasWidth,
        canvasHeight: canvasHeight,
        fontName: gen.font,
        colorSpaceName: gen.color,
        jpegQuality: gen.jpeg_quality,
        sourceKeys: sortedSourceKeys,
        sources: manifest.sources,
        freshTokens: orderedTokens,
        variants: variants,
        cases: manifest.cases
    )
}

// MARK: - Oracle types

private struct PixelRect: Encodable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double
}

private struct OracleLine: Encodable {
    let line_index: Int
    let original_index: Int
    let row_id: String
    let text: String
    let truth: String
    let ink_bounds_px: PixelRect
    let normalized_rect: PixelRect
}

private struct RenderedFileInfo: Encodable {
    let path: String
    let sha256: String
    let byte_count: Int
    let width: Int
    let height: Int
}

private struct RenderedTextInfo: Encodable {
    let path: String
    let sha256: String
    let byte_count: Int
}

private struct OracleSource: Encodable {
    let source: String
    let source_index: Int
    let png: RenderedFileInfo
    let jpeg: RenderedFileInfo
    let text: RenderedTextInfo
    let lines: [OracleLine]
}

private struct OracleGeometry: Encodable {
    let canvas_width: Int
    let canvas_height: Int
    let font: String
    let font_px: Int
    let left_px: Int
    let top_px: Int
    let row_step_px: Int
    let background: String
    let foreground: String
    let color: String
    let jpeg_quality: Double
    let rows_reversed: Bool
    let fresh_applied: Bool
}

private struct OracleVariant: Encodable {
    let geometry: OracleGeometry
    let sources: [OracleSource]
}

private struct OracleCaseFile: Encodable {
    let source: String
    let source_index: Int
    let path: String
    let sha256: String
}

private struct OracleCaseVariant: Encodable {
    let files: [OracleCaseFile]
}

private struct OracleCase: Encodable {
    let id: String
    let surface: String
    let sources: [String]
    let sections: [String]
    let group: String
    let variants: [String: OracleCaseVariant]
}

private struct OracleDocument: Encodable {
    let schema: String
    let manifest_schema: String
    let manifest_sha256: String
    let os_version: String
    let architecture: String
    let variants: [String: OracleVariant]
    let cases: [OracleCase]
}

// MARK: - Rendering and file output

private func sha256Hex(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

private func encodeImage(_ cgImage: CGImage, type: UTType, properties: CFDictionary?) throws -> Data {
    let mutable = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(mutable, type.identifier as CFString, 1, nil) else {
        throw RenderFailure(message: "Unable to create image destination for \(type.identifier).")
    }
    CGImageDestinationAddImage(destination, cgImage, properties)
    guard CGImageDestinationFinalize(destination) else {
        throw RenderFailure(message: "Failed to encode image as \(type.identifier).")
    }
    return mutable as Data
}

private func renderSourceImage(
    sourceKey: String,
    rows: [(originalIndex: Int, row: SourceRow, renderedText: String)],
    variant: VariantSpec,
    manifest: ValidatedManifest
) throws -> (png: Data, jpeg: Data, text: Data, lines: [OracleLine]) {
    let width = manifest.canvasWidth
    let height = manifest.canvasHeight
    guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else {
        throw RenderFailure(message: "sRGB color space is unavailable.")
    }
    let bitmapInfo = CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    ) else {
        throw RenderFailure(message: "Unable to allocate \(width)x\(height) bitmap context.")
    }

    // Opaque sRGB background fill.
    context.setFillColor(variant.background.cgColor(in: colorSpace))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))

    let font = try resolveFont(named: manifest.fontName, pixelSize: variant.fontPx)
    let fgCGColor = variant.foreground.cgColor(in: colorSpace)
    let ascent = Double(CTFontGetAscent(font))
    let descent = Double(CTFontGetDescent(font))
    let attributes: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): fgCGColor,
    ]

    context.textMatrix = .identity
    var oracleLines: [OracleLine] = []
    oracleLines.reserveCapacity(rows.count)
    var previousBottomY: Double = -1

    for (lineIdx, item) in rows.enumerated() {
        let rowTop = Double(variant.topPx) + Double(lineIdx) * Double(variant.rowStepPx)
        let baselineTopDown = rowTop + ascent
        let lineBottomTopDown = baselineTopDown + descent
        let baselineCG = Double(height) - baselineTopDown

        let attributed = NSAttributedString(string: item.renderedText, attributes: attributes)
        let line = CTLineCreateWithAttributedString(attributed)
        let typographicWidth = CTLineGetTypographicBounds(line, nil, nil, nil)
        let glyphBounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)

        guard glyphBounds.width > 0, glyphBounds.height > 0 else {
            throw RenderFailure(
                message: "Source \(sourceKey) row \(item.row.id) in variant \(variant.name) produced empty ink bounds."
            )
        }

        let inkMinX = Double(variant.leftPx) + Double(glyphBounds.minX)
        let inkMaxX = Double(variant.leftPx) + Double(glyphBounds.maxX)
        let inkWidth = Double(glyphBounds.width)
        let inkHeight = Double(glyphBounds.height)
        let inkTopY = Double(height) - (baselineCG + Double(glyphBounds.maxY))
        let inkBottomY = Double(height) - (baselineCG + Double(glyphBounds.minY))

        // Enforce strict horizontal and vertical canvas-fit limits for every row.
        guard Double(variant.leftPx) >= 0,
              inkMinX >= 0,
              inkMaxX <= Double(width),
              Double(variant.leftPx) + typographicWidth <= Double(width) else {
            throw RenderFailure(
                message: "Row \(item.row.id) in source \(sourceKey) (\(variant.name)) overflows canvas width \(width)."
            )
        }
        guard rowTop >= 0,
              inkTopY >= 0,
              lineBottomTopDown <= Double(height),
              inkBottomY <= Double(height) else {
            throw RenderFailure(
                message: "Row \(item.row.id) in source \(sourceKey) (\(variant.name)) overflows canvas height \(height)."
            )
        }
        guard inkTopY > previousBottomY else {
            throw RenderFailure(
                message: "Row \(item.row.id) in source \(sourceKey) (\(variant.name)) overlaps the previous row vertically."
            )
        }
        previousBottomY = inkBottomY

        // Measure and draw at the exact baseline position before CTLineDraw advances textPosition.
        context.textPosition = CGPoint(x: CGFloat(variant.leftPx), y: CGFloat(baselineCG))
        CTLineDraw(line, context)

        let normX = max(0.0, min(1.0, inkMinX / Double(width)))
        let normY = max(0.0, min(1.0, inkTopY / Double(height)))
        let normW = min(1.0 - normX, inkWidth / Double(width))
        let normH = min(1.0 - normY, inkHeight / Double(height))
        guard normW > 0, normH > 0, normX + normW <= 1.0, normY + normH <= 1.0 else {
            throw RenderFailure(
                message: "Row \(item.row.id) in source \(sourceKey) (\(variant.name)) produced invalid normalized bounds."
            )
        }

        oracleLines.append(
            OracleLine(
                line_index: lineIdx,
                original_index: item.originalIndex,
                row_id: item.row.id,
                text: item.renderedText,
                truth: item.row.truth,
                ink_bounds_px: PixelRect(x: inkMinX, y: inkTopY, width: inkWidth, height: inkHeight),
                normalized_rect: PixelRect(x: normX, y: normY, width: normW, height: normH)
            )
        )
    }

    guard let cgImage = context.makeImage() else {
        throw RenderFailure(message: "Failed to materialize CGImage for source \(sourceKey) (\(variant.name)).")
    }

    let pngData = try encodeImage(cgImage, type: .png, properties: nil)
    let jpegProps = [kCGImageDestinationLossyCompressionQuality: manifest.jpegQuality] as CFDictionary
    let jpegData = try encodeImage(cgImage, type: .jpeg, properties: jpegProps)

    let textContent = rows.map(\.renderedText).joined(separator: "\n") + "\n"
    let textData = Data(textContent.utf8)
    return (pngData, jpegData, textData, oracleLines)
}

private enum ItemKind {
    case missing
    case regularFile
    case directory
    case symlink
    case other
}

private func lstatItemKind(atPath path: String) throws -> ItemKind {
    var st = stat()
    if Darwin.lstat(path, &st) != 0 {
        if errno == ENOENT {
            return .missing
        }
        throw RenderFailure(message: "Unable to inspect path \(safeLabel(path)).")
    }
    switch st.st_mode & S_IFMT {
    case S_IFREG: return .regularFile
    case S_IFDIR: return .directory
    case S_IFLNK: return .symlink
    default: return .other
    }
}

private func writeFileSafely(_ data: Data, to url: URL, fileManager: FileManager) throws {
    let dir = url.deletingLastPathComponent()
    try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
    let kind = try lstatItemKind(atPath: url.path)
    guard kind == .missing || kind == .regularFile else {
        throw RenderFailure(message: "Refusing to overwrite symlink or non-regular file at \(safeLabel(url.lastPathComponent)).")
    }
    try data.write(to: url, options: .atomic)
}

private struct ValidatedOutputRoot {
    let resolvedURL: URL
    let hadValidMarker: Bool
}

private func hasValidOutputMarker(in resolvedDir: URL, fileManager: FileManager) throws -> Bool {
    let entries = try fileManager.contentsOfDirectory(atPath: resolvedDir.path)
    if entries.isEmpty {
        return false
    }
    guard !entries.contains(".git") else {
        throw RenderFailure(message: "Refusing to write into repository root or .git directory.")
    }
    let markerURL = resolvedDir.appendingPathComponent(Limits.outputMarkerName)
    let markerKind = try lstatItemKind(atPath: markerURL.path)
    guard markerKind == .regularFile,
          let markerData = try? Data(contentsOf: markerURL),
          markerData == Data(Limits.outputMarkerContent.utf8) else {
        throw RenderFailure(
            message: "Refusing to write into non-empty directory \(safeLabel(resolvedDir.lastPathComponent)) without a valid \(Limits.outputMarkerName) marker."
        )
    }
    return true
}

private func preflightOutputRoot(_ rawArg: String, fileManager: FileManager) throws -> ValidatedOutputRoot {
    let rawURL = URL(fileURLWithPath: rawArg)
    let standardized = rawURL.standardizedFileURL
    let kind = try lstatItemKind(atPath: standardized.path)
    switch kind {
    case .missing:
        let resolved = standardized.resolvingSymlinksInPath().standardizedFileURL
        return ValidatedOutputRoot(resolvedURL: resolved, hadValidMarker: false)
    case .directory:
        let resolved = standardized.resolvingSymlinksInPath().standardizedFileURL
        let hadMarker = try hasValidOutputMarker(in: resolved, fileManager: fileManager)
        return ValidatedOutputRoot(resolvedURL: resolved, hadValidMarker: hadMarker)
    case .symlink, .regularFile, .other:
        throw RenderFailure(message: "Output path \(safeLabel(rawArg)) must be a real directory, not a symlink or file.")
    }
}

private func prepareValidatedOutputRoot(_ target: ValidatedOutputRoot, fileManager: FileManager) throws {
    let kind = try lstatItemKind(atPath: target.resolvedURL.path)
    switch kind {
    case .missing:
        try fileManager.createDirectory(at: target.resolvedURL, withIntermediateDirectories: true)
    case .directory:
        _ = try hasValidOutputMarker(in: target.resolvedURL, fileManager: fileManager)
    case .symlink, .regularFile, .other:
        throw RenderFailure(message: "Output path must be a real directory, not a symlink or file.")
    }
    if target.hadValidMarker {
        for sub in ["sources", "cases", "oracle.json", Limits.outputMarkerName] {
            let itemURL = target.resolvedURL.appendingPathComponent(sub)
            let subKind = try lstatItemKind(atPath: itemURL.path)
            if subKind == .missing {
                continue
            }
            guard subKind == .directory || subKind == .regularFile else {
                throw RenderFailure(message: "Refusing to modify symlink or special entry \(safeLabel(sub)) in output directory.")
            }
            try fileManager.removeItem(at: itemURL)
        }
    }
}

private func currentArchitecture() -> String {
    var systemInfo = utsname()
    uname(&systemInfo)
    return withUnsafePointer(to: &systemInfo.machine) { ptr in
        ptr.withMemoryRebound(to: CChar.self, capacity: Int(_SYS_NAMELEN)) { cPtr in
            String(cString: cPtr)
        }
    }
}

private func run(arguments: [String]) throws {
    if arguments.count == 2 && (arguments[1] == "-h" || arguments[1] == "--help") {
        print("Usage: swift benchmarks/render.swift <manifest-json> <output-dir>")
        return
    }
    guard arguments.count == 3 else {
        throw RenderFailure(message: "Usage: swift benchmarks/render.swift <manifest-json> <output-dir>")
    }

    let fileManager = FileManager.default
    let manifestURL = URL(fileURLWithPath: arguments[1]).standardizedFileURL
    let outputTarget = try preflightOutputRoot(arguments[2], fileManager: fileManager)

    let manifestKind = try lstatItemKind(atPath: manifestURL.path)
    guard manifestKind == .regularFile else {
        throw RenderFailure(message: "Manifest path must be an existing regular non-symlink file.")
    }
    let manifestAttrs = try manifestURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
    guard manifestAttrs.isSymbolicLink != true, manifestAttrs.isRegularFile == true else {
        throw RenderFailure(message: "Manifest path must be a regular non-symlink file.")
    }
    if let size = manifestAttrs.fileSize, size > Limits.maxManifestBytes {
        throw RenderFailure(message: "Manifest exceeds maximum size of \(Limits.maxManifestBytes) bytes.")
    }

    let rawData = try Data(contentsOf: manifestURL)
    guard !rawData.isEmpty, rawData.count <= Limits.maxManifestBytes else {
        throw RenderFailure(message: "Manifest size must be in 1...\(Limits.maxManifestBytes) bytes.")
    }

    var jsonChecker = StrictJSONChecker(data: rawData)
    try jsonChecker.validate()

    let decoded: Manifest
    do {
        decoded = try JSONDecoder().decode(Manifest.self, from: rawData)
    } catch {
        throw RenderFailure(message: "Manifest JSON schema mismatch: \(error.localizedDescription)")
    }

    let validated = try validateManifest(decoded)

    var oracleVariants: [String: OracleVariant] = [:]
    var renderedPayloads: [String: [String: (png: Data, jpeg: Data, text: Data, pngSHA: String, jpegSHA: String, textSHA: String)]] = [:]

    for variant in validated.variants {
        var variantSources: [OracleSource] = []
        var variantPayloads: [String: (png: Data, jpeg: Data, text: Data, pngSHA: String, jpegSHA: String, textSHA: String)] = [:]

        for (sourceIdx, sourceKey) in validated.sourceKeys.enumerated() {
            let rawRows = validated.sources[sourceKey]!
            let indexedRows: [(originalIndex: Int, row: SourceRow, renderedText: String)] = try rawRows.enumerated().map { idx, row in
                let text = variant.applyFreshTokens
                    ? try applyFreshTokens(to: row.text, orderedLongestFirst: validated.freshTokens)
                    : row.text
                return (originalIndex: idx, row: row, renderedText: text)
            }
            let orderedRows = variant.reverseRows ? Array(indexedRows.reversed()) : indexedRows
            let rendered = try renderSourceImage(
                sourceKey: sourceKey,
                rows: orderedRows,
                variant: variant,
                manifest: validated
            )

            let pngRel = "sources/\(variant.name)/\(sourceKey).png"
            let jpgRel = "sources/\(variant.name)/\(sourceKey).jpg"
            let txtRel = "sources/\(variant.name)/\(sourceKey).txt"

            let pngSHA = sha256Hex(rendered.png)
            let jpgSHA = sha256Hex(rendered.jpeg)
            let txtSHA = sha256Hex(rendered.text)

            variantPayloads[sourceKey] = (rendered.png, rendered.jpeg, rendered.text, pngSHA, jpgSHA, txtSHA)
            variantSources.append(
                OracleSource(
                    source: sourceKey,
                    source_index: sourceIdx,
                    png: RenderedFileInfo(
                        path: pngRel,
                        sha256: pngSHA,
                        byte_count: rendered.png.count,
                        width: validated.canvasWidth,
                        height: validated.canvasHeight
                    ),
                    jpeg: RenderedFileInfo(
                        path: jpgRel,
                        sha256: jpgSHA,
                        byte_count: rendered.jpeg.count,
                        width: validated.canvasWidth,
                        height: validated.canvasHeight
                    ),
                    text: RenderedTextInfo(
                        path: txtRel,
                        sha256: txtSHA,
                        byte_count: rendered.text.count
                    ),
                    lines: rendered.lines
                )
            )
        }

        renderedPayloads[variant.name] = variantPayloads
        oracleVariants[variant.name] = OracleVariant(
            geometry: OracleGeometry(
                canvas_width: validated.canvasWidth,
                canvas_height: validated.canvasHeight,
                font: validated.fontName,
                font_px: variant.fontPx,
                left_px: variant.leftPx,
                top_px: variant.topPx,
                row_step_px: variant.rowStepPx,
                background: variant.background.hex,
                foreground: variant.foreground.hex,
                color: validated.colorSpaceName,
                jpeg_quality: validated.jpegQuality,
                rows_reversed: variant.reverseRows,
                fresh_applied: variant.applyFreshTokens
            ),
            sources: variantSources
        )
    }

    // Build ordered per-case fixture metadata and output map before touching disk.
    var pendingFiles: [(relPath: String, data: Data)] = []
    for variant in validated.variants {
        for sourceKey in validated.sourceKeys {
            let payload = renderedPayloads[variant.name]![sourceKey]!
            pendingFiles.append(("sources/\(variant.name)/\(sourceKey).png", payload.png))
            pendingFiles.append(("sources/\(variant.name)/\(sourceKey).jpg", payload.jpeg))
            pendingFiles.append(("sources/\(variant.name)/\(sourceKey).txt", payload.text))
        }
    }

    var oracleCases: [OracleCase] = []
    for item in validated.cases {
        var caseVariants: [String: OracleCaseVariant] = [:]
        for variant in validated.variants {
            var files: [OracleCaseFile] = []
            for (srcIdx, srcKey) in item.sources.enumerated() {
                let payload = renderedPayloads[variant.name]![srcKey]!
                let ext: String
                let bytes: Data
                let digest: String
                switch item.surface {
                case "png", "Preview":
                    ext = "png"
                    bytes = payload.png
                    digest = payload.pngSHA
                case "jpeg":
                    ext = "jpg"
                    bytes = payload.jpeg
                    digest = payload.jpegSHA
                case "TextEdit":
                    ext = "txt"
                    bytes = payload.text
                    digest = payload.textSHA
                default:
                    throw RenderFailure(message: "Unsupported surface \(safeLabel(item.surface)).")
                }
                let fileName = String(format: "%02d_%@.%@", srcIdx + 1, srcKey, ext)
                let relPath = "cases/\(item.id)/\(variant.name)/\(fileName)"
                pendingFiles.append((relPath, bytes))
                files.append(OracleCaseFile(source: srcKey, source_index: srcIdx, path: relPath, sha256: digest))
            }
            caseVariants[variant.name] = OracleCaseVariant(files: files)
        }
        oracleCases.append(
            OracleCase(
                id: item.id,
                surface: item.surface,
                sources: item.sources,
                sections: item.sections,
                group: item.group,
                variants: caseVariants
            )
        )
    }

    let osVer = ProcessInfo.processInfo.operatingSystemVersion
    let osString = "\(osVer.majorVersion).\(osVer.minorVersion).\(osVer.patchVersion)"
    let oracle = OracleDocument(
        schema: Limits.oracleSchema,
        manifest_schema: Limits.expectedSchema,
        manifest_sha256: sha256Hex(rawData),
        os_version: osString,
        architecture: currentArchitecture(),
        variants: oracleVariants,
        cases: oracleCases
    )

    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    var oracleData = try encoder.encode(oracle)
    oracleData.append(0x0A)
    pendingFiles.append(("oracle.json", oracleData))
    pendingFiles.append((Limits.outputMarkerName, Data(Limits.outputMarkerContent.utf8)))

    // Write all outputs only after every validation, fit check, and render succeeded.
    try prepareValidatedOutputRoot(outputTarget, fileManager: fileManager)
    for file in pendingFiles {
        try writeFileSafely(
            file.data,
            to: outputTarget.resolvedURL.appendingPathComponent(file.relPath),
            fileManager: fileManager
        )
    }

    let imageCount = validated.variants.count * validated.sourceKeys.count * 2
    let textCount = validated.variants.count * validated.sourceKeys.count
    print(
        "Rendered \(validated.sourceKeys.count) sources across \(validated.variants.count) variants " +
        "(\(imageCount) images, \(textCount) text fixtures, \(validated.cases.count) case sets) to \(arguments[2])."
    )
}

do {
    try run(arguments: CommandLine.arguments)
} catch let failure as RenderFailure {
    fputs("Render failed: \(failure.message)\n", stderr)
    exit(1)
} catch {
    fputs("Render failed: \(error.localizedDescription)\n", stderr)
    exit(1)
}
