// A08 feasibility probe. Not product code.
//
// Sends at most one synthetic request to Apple's built-in on-device model, and only while the Mac
// has no network path. It never asks for a download and has no cloud or other fallback.
// Output is limited to the OS version, availability, outcome names and duration.
//
//   swift Tests/spikes/ModelProbe.swift                  classify now
//   swift Tests/spikes/ModelProbe.swift --wait-offline   wait up to 60 minutes for the network to go away
//   swift Tests/spikes/ModelProbe.swift --self-test      check outcome names without any model request
import Foundation
import FoundationModels
import Network
import os

enum Outcome: String {
    case supported = "supported_generation"
    case wrongIntent = "generated_but_wrong_intent"
    case invalidOutput = "invalid_output"
    case notEligible = "device_not_eligible"
    case notEnabled = "apple_intelligence_not_enabled"
    case missingAssets = "missing_assets"
    case unsupportedEnglish = "english_not_supported"
    case refused = "refused_request"
    case timedOut = "timed_out"
    case notOffline = "not_offline"
    case networkReturned = "network_returned_during_request"
    case otherFailure = "other_failure"
}

func emit(_ key: String, _ value: String) {
    print("\(key)=\(value)")
    fflush(stdout)
}

func finish(_ outcome: Outcome) -> Never {
    emit("outcome", outcome.rawValue)
    exit(outcome == .supported ? 0 : 1)
}

// MARK: - Classification

func classify(_ reason: SystemLanguageModel.Availability.UnavailableReason) -> Outcome {
    switch reason {
    case .deviceNotEligible: return .notEligible
    case .appleIntelligenceNotEnabled: return .notEnabled
    case .modelNotReady: return .missingAssets
    @unknown default: return .otherFailure
    }
}

func classify(_ error: any Error) -> Outcome {
    guard let error = error as? LanguageModelSession.GenerationError else { return .otherFailure }
    switch error {
    case .assetsUnavailable: return .missingAssets
    case .refusal, .guardrailViolation: return .refused
    case .unsupportedLanguageOrLocale: return .unsupportedEnglish
    case .decodingFailure: return .invalidOutput
    default: return .otherFailure
    }
}

// MARK: - The one synthetic intent

struct Intent: Equatable {
    let sections: [String]
    let group: String
}

enum Request {
    static let allowedSections = ["decision", "action", "blocker", "question"]
    static let allowedGroups = ["section", "source"]
    static let instructions = """
        Convert the request into an ordered list of section names and one grouping. \
        Keep the order the request asks for. Include only sections the request names.
        """
    static let prompt = "List blockers first, then actions. Group the result by source."
    static let expected = Intent(sections: ["blocker", "action"], group: "source")

    static func schema() throws -> GenerationSchema {
        let section = DynamicGenerationSchema(name: "Section", anyOf: allowedSections)
        let group = DynamicGenerationSchema(name: "Group", anyOf: allowedGroups)
        let root = DynamicGenerationSchema(name: "Intent", properties: [
            .init(name: "sections", schema: DynamicGenerationSchema(
                arrayOf: DynamicGenerationSchema(referenceTo: "Section"), minimumElements: 1, maximumElements: 4)),
            .init(name: "group", schema: DynamicGenerationSchema(referenceTo: "Group")),
        ])
        return try GenerationSchema(root: root, dependencies: [section, group])
    }
}

/// The schema constrains the model, but its output is still checked as untrusted data.
func validate(_ content: GeneratedContent) -> Intent? {
    guard case .structure(let properties, _) = content.kind, Set(properties.keys) == ["sections", "group"],
          case .array(let items)? = properties["sections"]?.kind, (1...4).contains(items.count),
          case .string(let group)? = properties["group"]?.kind, Request.allowedGroups.contains(group) else { return nil }
    var sections: [String] = []
    for item in items {
        guard case .string(let name) = item.kind, Request.allowedSections.contains(name), !sections.contains(name) else {
            return nil
        }
        sections.append(name)
    }
    return Intent(sections: sections, group: group)
}

// MARK: - Network state

/// Remembers the current path and whether a path appeared since the request began.
final class NetworkWatch: Sendable {
    private struct State { var known = false; var online = true; var onlineSinceMark = false }
    private let state = OSAllocatedUnfairLock(initialState: State())
    private let monitor = NWPathMonitor()

    func start() {
        monitor.pathUpdateHandler = { [state] path in
            let online = path.status != .unsatisfied
            state.withLock { $0.known = true; $0.online = online; if online { $0.onlineSinceMark = true } }
        }
        monitor.start(queue: DispatchQueue(label: "a08.network"))
    }

    /// Unknown counts as online.
    var isOffline: Bool { state.withLock { $0.known && !$0.online } }
    func mark() { state.withLock { $0.onlineSinceMark = !$0.known || $0.online } }
    var stayedOffline: Bool { state.withLock { !$0.onlineSinceMark && !$0.online } }
}

// MARK: - Self test

func selfTest() -> Never {
    let context = LanguageModelSession.GenerationError.Context(debugDescription: "synthetic")
    let refusal = LanguageModelSession.GenerationError.Refusal(transcriptEntries: [])
    func content(_ sections: [String], _ group: String) -> GeneratedContent {
        GeneratedContent(kind: .structure(properties: [
            "sections": GeneratedContent(kind: .array(sections.map { GeneratedContent(kind: .string($0)) })),
            "group": GeneratedContent(kind: .string(group)),
        ], orderedKeys: ["sections", "group"]))
    }
    let checks: [(String, Bool)] = [
        ("model_not_ready", classify(.modelNotReady) == .missingAssets),
        ("not_enabled", classify(.appleIntelligenceNotEnabled) == .notEnabled),
        ("not_eligible", classify(.deviceNotEligible) == .notEligible),
        ("assets_unavailable", classify(LanguageModelSession.GenerationError.assetsUnavailable(context)) == .missingAssets),
        ("refusal", classify(LanguageModelSession.GenerationError.refusal(refusal, context)) == .refused),
        ("guardrail", classify(LanguageModelSession.GenerationError.guardrailViolation(context)) == .refused),
        ("language", classify(LanguageModelSession.GenerationError.unsupportedLanguageOrLocale(context)) == .unsupportedEnglish),
        ("unrelated_error", classify(CancellationError()) == .otherFailure),
        ("valid_intent", validate(content(["blocker", "action"], "source")) == Request.expected),
        ("order_matters", validate(content(["action", "blocker"], "source")) != Request.expected),
        ("unknown_section", validate(content(["delete"], "source")) == nil),
        ("repeated_section", validate(content(["action", "action"], "source")) == nil),
        ("unknown_group", validate(content(["action"], "project")) == nil),
        ("empty_sections", validate(content([], "source")) == nil),
        ("schema_builds", (try? Request.schema()) != nil),
    ]
    for (name, passed) in checks { emit("self_test_\(name)", passed ? "pass" : "fail") }
    exit(checks.allSatisfy(\.1) ? 0 : 1)
}

// MARK: - Probe

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.isEmpty || arguments == ["--wait-offline"] || arguments == ["--self-test"] else {
    fputs("Usage: swift Tests/spikes/ModelProbe.swift [--wait-offline | --self-test]\n", stderr)
    exit(2)
}
if arguments == ["--self-test"] { selfTest() }

let version = ProcessInfo.processInfo.operatingSystemVersion
emit("os", "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)")

let model = SystemLanguageModel.default
switch model.availability {
case .available:
    emit("availability", "available")
case .unavailable(let reason):
    emit("availability", "unavailable")
    finish(classify(reason))
}
let english = model.supportsLocale(Locale(identifier: "en_US"))
emit("english_supported", english ? "yes" : "no")
guard english else { finish(.unsupportedEnglish) }

let network = NetworkWatch()
network.start()
let clock = ContinuousClock()
let waitLimit: Duration = arguments == ["--wait-offline"] ? .seconds(3600) : .seconds(2)
let waitStart = clock.now
while !network.isOffline, clock.now - waitStart < waitLimit {
    try await Task.sleep(for: .milliseconds(250))
}
guard network.isOffline else { finish(.notOffline) }
emit("offline_before_request", "yes")

// Availability can change with connectivity, so ask again before the single request.
if case .unavailable(let reason) = model.availability {
    emit("availability_offline", "unavailable")
    finish(classify(reason))
}
emit("availability_offline", "available")

network.mark()
let schema = try Request.schema()
let started = clock.now
// The framework may not stop promptly when cancelled, so the deadline ends the process.
let deadline = Task.detached {
    try await Task.sleep(for: .seconds(15))
    finish(.timedOut)
}
let result: Result<GeneratedContent, any Error>
do {
    let session = LanguageModelSession(model: model, instructions: Request.instructions)
    let options = GenerationOptions(sampling: .greedy, maximumResponseTokens: 120)
    result = .success(try await session.respond(to: Request.prompt, schema: schema, options: options).content)
} catch {
    result = .failure(error)
}
deadline.cancel()
let elapsed = (clock.now - started).components
emit("duration_ms", String(elapsed.seconds * 1000 + elapsed.attoseconds / 1_000_000_000_000_000))
guard network.stayedOffline else { finish(.networkReturned) }
emit("offline_after_request", "yes")

switch result {
case .failure(let error):
    finish(classify(error))
case .success(let content):
    guard let intent = validate(content) else { finish(.invalidOutput) }
    emit("intent_order_correct", intent.sections == Request.expected.sections ? "yes" : "no")
    emit("intent_group_correct", intent.group == Request.expected.group ? "yes" : "no")
    finish(intent == Request.expected ? .supported : .wrongIntent)
}
