// A07 feasibility probe. Not product code.
//
// Launched only by scripts/probe-picker.sh from a disposable, ad hoc signed bundle.
// The founder operates the system picker. The probe prints `key=yes` or `key=no` lines
// and never prints titles, paths, sizes, identifiers or pixels. Frames stay in memory.
import AppKit
import CoreGraphics
import ScreenCaptureKit
import Security

// MARK: - Output

@MainActor
func report(_ key: String, _ value: Bool) {
    print("\(key)=\(value ? "yes" : "no")")
    fflush(stdout)
}

// MARK: - Owner identity

enum AllowedApp: String {
    case textEdit = "com.apple.TextEdit"
    case preview = "com.apple.Preview"
}

/// Checks the running process against Apple's own signature. A bundle string alone is never enough.
func isAppleSigned(pid: pid_t, as app: AllowedApp) -> Bool {
    var code: SecCode?
    let attributes = [kSecGuestAttributePid: NSNumber(value: pid)] as CFDictionary
    guard SecCodeCopyGuestWithAttributes(nil, attributes, [], &code) == errSecSuccess, let code else { return false }
    var requirement: SecRequirement?
    let text = "identifier \"\(app.rawValue)\" and anchor apple" as CFString
    guard SecRequirementCreateWithString(text, [], &requirement) == errSecSuccess, let requirement else { return false }
    return SecCodeCheckValidity(code, [], requirement) == errSecSuccess
}

// MARK: - Window server view, readable without Screen Recording access

struct WindowFacts: Equatable {
    let pid: pid_t
    let layer: Int
    let bounds: CGRect
}

func onScreenWindows() -> [(id: CGWindowID, facts: WindowFacts)] {
    let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
    guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[CFString: Any]] else { return [] }
    return list.compactMap { item in
        guard let number = item[kCGWindowNumber] as? NSNumber,
              let pid = item[kCGWindowOwnerPID] as? NSNumber,
              let layer = item[kCGWindowLayer] as? NSNumber,
              let raw = item[kCGWindowBounds] as? NSDictionary,
              let bounds = CGRect(dictionaryRepresentation: raw as CFDictionary) else { return nil }
        return (number.uint32Value, WindowFacts(pid: pid.int32Value, layer: layer.intValue, bounds: bounds))
    }
}

// MARK: - Grant validation

struct Grant {
    let windowID: CGWindowID
    let app: AllowedApp
    let facts: WindowFacts
}

/// Read-only observations about a returned filter. Every `nil` or mismatch denies.
struct FilterFindings {
    var styleIsWindow = false
    var exactlyOneWindow = false
    var noDisplayListed = false
    var ownerReported = false
    var ownerMatchesWindowServer = false
    var ownerNamedAsExpected = false
    var ownerSigned = false
    var grant: Grant?
}

func inspect(_ filter: SCContentFilter, expecting app: AllowedApp) -> FilterFindings {
    var found = FilterFindings()
    found.styleIsWindow = filter.style == .window
    found.exactlyOneWindow = filter.includedWindows.count == 1
    found.noDisplayListed = filter.includedDisplays.isEmpty
    guard found.styleIsWindow, found.exactlyOneWindow, let window = filter.includedWindows.first else { return found }
    guard let owner = window.owningApplication else { return found }
    found.ownerReported = true
    guard let facts = onScreenWindows().first(where: { $0.id == window.windowID })?.facts else { return found }
    found.ownerMatchesWindowServer = facts.pid == owner.processID && facts.layer == 0
    found.ownerNamedAsExpected = owner.bundleIdentifier == app.rawValue
    found.ownerSigned = isAppleSigned(pid: facts.pid, as: app)
    if found.ownerMatchesWindowServer, found.ownerNamedAsExpected, found.ownerSigned {
        found.grant = Grant(windowID: window.windowID, app: app, facts: facts)
    }
    return found
}

/// The picker can still be animating the window when it returns. Wait until the window server reports the
/// same facts for half a second, then let `inspect` record them. A window that never settles is denied.
@MainActor
func settles(_ filter: SCContentFilter) async -> Bool {
    guard let id = filter.includedWindows.first?.windowID else { return false }
    var last: WindowFacts?
    var repeats = 0
    for _ in 0..<50 {
        let now = onScreenWindows().first { $0.id == id }?.facts
        repeats = now != nil && now == last ? repeats + 1 : 0
        if repeats == 5 { return true }
        last = now
        try? await Task.sleep(for: .milliseconds(100))
    }
    return false
}

/// Run immediately before and after the single capture. Lost, moved or re-owned windows deny.
func isStillCurrent(_ grant: Grant) -> Bool {
    guard let facts = onScreenWindows().first(where: { $0.id == grant.windowID })?.facts else { return false }
    return facts == grant.facts && isAppleSigned(pid: facts.pid, as: grant.app)
}

// MARK: - Pixel checks

struct PixelShares {
    var opaque = 0.0
    var magenta = 0.0
    var cyan = 0.0
}

func pixelShares(of image: CGImage) -> PixelShares? {
    let width = image.width, height = image.height
    guard width > 0, height > 0, width <= 16_384, height <= 16_384,
          let space = CGColorSpace(name: CGColorSpace.sRGB),
          let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    guard let data = context.data else { return nil }
    let bytes = data.assumingMemoryBound(to: UInt8.self)
    var opaque = 0, magenta = 0, cyan = 0
    for pixel in 0..<(width * height) {
        let r = bytes[pixel * 4], g = bytes[pixel * 4 + 1], b = bytes[pixel * 4 + 2], a = bytes[pixel * 4 + 3]
        if a > 250 { opaque += 1 }
        if r > 180, g < 110, b > 180 { magenta += 1 }
        if r < 110, g > 180, b > 180 { cyan += 1 }
    }
    let total = Double(width * height)
    return PixelShares(opaque: Double(opaque) / total, magenta: Double(magenta) / total, cyan: Double(cyan) / total)
}

// MARK: - One picker presentation

enum PickEvent {
    case picked(SCContentFilter)
    case cancelled
    case failed
    case timedOut
}

/// Carries a framework object from the callback queue to the main actor, which is its only later user.
struct Transfer: @unchecked Sendable { let event: PickEvent }

@MainActor
final class PickerSession: NSObject, SCContentSharingPickerObserver {
    private var waiting: CheckedContinuation<Transfer, Never>?
    private(set) var callbacksAfterClose = 0
    private var closed = false

    func pick(timeout: Duration) async -> PickEvent {
        let picker = SCContentSharingPicker.shared
        var configuration = SCContentSharingPickerConfiguration()
        configuration.allowedPickerModes = .singleWindow
        configuration.allowsChangingSelectedContent = false
        if let own = Bundle.main.bundleIdentifier { configuration.excludedBundleIDs = [own] }
        picker.defaultConfiguration = configuration
        picker.maximumStreamCount = 1
        picker.add(self)
        picker.isActive = true
        let deadline = Task { @MainActor in
            try await Task.sleep(for: timeout)
            self.finish(Transfer(event: .timedOut))
        }
        let result = await withCheckedContinuation { continuation in
            waiting = continuation
            picker.present(using: .window)
        }
        deadline.cancel()
        return result.event
    }

    /// The picker stays active until the still has returned, in case macOS ties the choice to an active picker.
    func end() {
        SCContentSharingPicker.shared.isActive = false
        SCContentSharingPicker.shared.remove(self)
    }

    private func finish(_ result: Transfer) {
        guard !closed, let continuation = waiting else {
            callbacksAfterClose += 1
            return
        }
        closed = true
        waiting = nil
        continuation.resume(returning: result)
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        Task { @MainActor in self.finish(Transfer(event: .cancelled)) }
    }

    nonisolated func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter,
                                          for stream: SCStream?) {
        let transfer = Transfer(event: .picked(filter))
        Task { @MainActor in self.finish(transfer) }
    }

    nonisolated func contentSharingPickerStartDidFailWithError(_ error: any Error) {
        Task { @MainActor in self.finish(Transfer(event: .failed)) }
    }
}

// MARK: - Guided session

@MainActor
final class Probe: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let label = NSTextField(wrappingLabelWithString: "")
    private let button = NSButton(title: "", target: nil, action: nil)
    private var window: NSWindow?
    private var pressed: CheckedContinuation<Void, Never>?
    private var captures = 0
    private var stills = 0
    private var accessDeclined = false
    private var finished = false
    private var sessions: [PickerSession] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        let panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 210),
                             styleMask: [.titled, .closable], backing: .buffered, defer: false)
        panel.title = "Oncepath window check"
        panel.isReleasedWhenClosed = false
        panel.isRestorable = false
        panel.delegate = self
        label.font = .systemFont(ofSize: 14)
        button.target = self
        button.action = #selector(press)
        button.keyEquivalent = "\r"
        let stack = NSStackView(views: [label, button])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 18
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        panel.contentView = stack
        label.preferredMaxLayoutWidth = 420
        if let screen = NSScreen.main?.visibleFrame {
            panel.setFrameTopLeftPoint(NSPoint(x: screen.maxX - 480, y: screen.maxY - 20))
        }
        window = panel
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate()
        Task { await run(); NSApp.terminate(nil) }
    }

    func windowWillClose(_ notification: Notification) {
        // Closing the window is Stop. Nothing is captured after this.
        if finished { return }
        report("session_completed", false)
        exit(0)
    }

    @objc private func press() {
        button.isEnabled = false
        let waiter = pressed
        pressed = nil
        waiter?.resume()
    }

    private func ask(_ text: String, button title: String) async {
        label.stringValue = text
        button.title = title
        button.isEnabled = true
        window?.orderFrontRegardless()
        await withCheckedContinuation { pressed = $0 }
    }

    /// `keepActive` is only for a choice that may lead to a still. The caller must then call `endPicker`.
    private func pick(keepActive: Bool = false) async -> PickEvent {
        let session = PickerSession()
        sessions.append(session)
        let event = await session.pick(timeout: .seconds(120))
        if !keepActive { session.end() }
        return event
    }

    private func endPicker() { sessions.last?.end() }

    private func run() async {
        report("standing_screen_access_before", CGPreflightScreenCaptureAccess())
        // The probe is not TextEdit, so a lookalike identity claim must fail the signature check.
        report("lookalike_owner_rejected", !isAppleSigned(pid: getpid(), as: .textEdit))

        await acceptWithOneRetry(.textEdit, key: "textedit",
                                 text: "Step 1 of 5. Click Choose, then pick the blank TextEdit window named synthetic.txt.")
        await acceptWithOneRetry(.preview, key: "preview",
                                 text: "Step 2 of 5. Click Choose, then pick the Preview window that is solid light blue.")
        await rejectFinder()
        await cancel()
        await rejectClosedWindow()

        try? await Task.sleep(for: .seconds(1))
        report("exactly_two_stills_taken", stills == 2)
        report("no_request_needed_repeating", captures == 2)
        report("late_picker_callbacks", sessions.contains { $0.callbacksAfterClose > 0 })
        report("picker_left_active", SCContentSharingPicker.shared.isActive)
        report("standing_screen_access_after", CGPreflightScreenCaptureAccess())
        await ask("All steps are done. Close the synthetic TextEdit, Preview and Finder windows, then click Finish.",
                  button: "Finish")
        finished = true
        report("session_completed", true)
    }

    /// A second try is offered only when nothing was captured. Its lines carry their own prefix,
    /// so the first refusal stays in the record.
    private func acceptWithOneRetry(_ app: AllowedApp, key: String, text: String) async {
        let before = captures
        await accept(app, key: key, text: text)
        guard captures == before else { return }
        await accept(app, key: "\(key)_second_try",
                     text: "That window was refused and nothing was captured. Please try once more. " + text)
    }

    private func accept(_ app: AllowedApp, key: String, text: String) async {
        await ask(text, button: "Choose")
        defer { endPicker() }
        guard case .picked(let filter) = await pick(keepActive: true) else {
            report("\(key)_picked", false)
            return
        }
        report("\(key)_picked", true)
        let settled = await settles(filter)
        report("\(key)_window_settled", settled)
        let found = inspect(filter, expecting: app)
        report("\(key)_style_is_window", found.styleIsWindow)
        report("\(key)_exactly_one_window", found.exactlyOneWindow)
        report("\(key)_no_display_listed", found.noDisplayListed)
        report("\(key)_owner_reported", found.ownerReported)
        report("\(key)_owner_matches_window_server", found.ownerMatchesWindowServer)
        report("\(key)_owner_named_as_expected", found.ownerNamedAsExpected)
        report("\(key)_owner_apple_signed", found.ownerSigned)
        guard settled, let grant = found.grant else {
            report("\(key)_accepted", false)
            return
        }
        report("\(key)_accepted", true)

        // A magenta cover sits over part of the chosen window. A true single-window still cannot contain it.
        label.stringValue = "Taking one still. The pink square is part of the check."
        let cover = showCover(over: grant.facts.bounds)
        defer { cover?.close() }
        try? await Task.sleep(for: .milliseconds(600))
        report("\(key)_cover_overlapped", coverIsAbove(cover, grant: grant))
        guard isStillCurrent(grant) else {
            report("\(key)_current_before_capture", false)
            let now = onScreenWindows().first { $0.id == grant.windowID }?.facts
            report("\(key)_still_on_screen", now != nil)
            report("\(key)_same_layer", now?.layer == grant.facts.layer)
            report("\(key)_same_position", now?.bounds.origin == grant.facts.bounds.origin)
            report("\(key)_same_size", now?.bounds.size == grant.facts.bounds.size)
            return
        }
        report("\(key)_current_before_capture", true)

        let configuration = SCStreamConfiguration()
        let scale = CGFloat(filter.pointPixelScale)
        configuration.width = max(1, Int((filter.contentRect.width * scale).rounded()))
        configuration.height = max(1, Int((filter.contentRect.height * scale).rounded()))
        configuration.showsCursor = false
        configuration.capturesAudio = false
        configuration.ignoreShadowsSingleWindow = true
        var image = await still(filter, configuration, key: key)
        // One more request is made only when the first returned nothing, and only for an unchanged window.
        // Declined access is final.
        if image == nil, !accessDeclined {
            try? await Task.sleep(for: .seconds(1))
            let current = isStillCurrent(grant)
            report("\(key)_current_before_second_request", current)
            if current { image = await still(filter, configuration, key: "\(key)_second_request") }
        }
        report("\(key)_current_after_capture", isStillCurrent(grant))
        guard let image, let shares = pixelShares(of: image) else { return }
        let sameShape = abs(filter.contentRect.width - grant.facts.bounds.width) <= 1
            && abs(filter.contentRect.height - grant.facts.bounds.height) <= 1
        report("\(key)_still_covers_only_window_bounds", sameShape)
        report("\(key)_still_has_content", shares.opaque > 0.9)
        report("\(key)_other_surface_absent", shares.magenta < 0.001)
        if app == .preview { report("\(key)_fixture_seen", shares.cyan > 0.2) }
    }

    private func still(_ filter: SCContentFilter, _ configuration: SCStreamConfiguration, key: String) async -> CGImage? {
        captures += 1
        report("\(key)_picker_active_at_request", SCContentSharingPicker.shared.isActive)
        do {
            let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
            stills += 1
            report("\(key)_still_returned", true)
            return image
        } catch {
            report("\(key)_still_returned", false)
            let code = (error as? SCStreamError)?.code
            accessDeclined = code == .userDeclined
            report("\(key)_error_access_declined", accessDeclined)
            report("\(key)_error_connection", code == .failedApplicationConnectionInvalid
                || code == .failedApplicationConnectionInterrupted || code == .failedNoMatchingApplicationContext)
            report("\(key)_error_failed_to_start", code == .failedToStart)
            report("\(key)_error_missing_entitlement", code == .missingEntitlements)
            report("\(key)_error_no_source", code == .noCaptureSource || code == .noWindowList)
            report("\(key)_error_bad_parameter", code == .invalidParameter)
            report("\(key)_error_internal", code == .internalError)
            report("\(key)_error_outside_capture_framework", code == nil)
            return nil
        }
    }

    private func rejectFinder() async {
        await ask("Step 3 of 5. Click Choose, then pick the Finder window. The check should refuse it.", button: "Choose")
        let before = captures
        guard case .picked(let filter) = await pick() else {
            report("finder_picked", false)
            return
        }
        report("finder_picked", true)
        let isFinder = filter.includedWindows.first?.owningApplication?.bundleIdentifier == "com.apple.finder"
        report("finder_owner_seen", isFinder)
        let refused = inspect(filter, expecting: .textEdit).grant == nil && inspect(filter, expecting: .preview).grant == nil
        report("finder_refused_without_capture", refused && captures == before)
    }

    private func cancel() async {
        await ask("Step 4 of 5. Click Choose, then cancel without picking anything. Press Escape or use the cancel control.",
                  button: "Choose")
        let before = captures
        let event = await pick()
        var cancelled = false
        if case .cancelled = event { cancelled = true }
        report("cancel_reported", cancelled)
        report("cancel_left_nothing_active", !SCContentSharingPicker.shared.isActive && captures == before)
    }

    private func rejectClosedWindow() async {
        await ask("Step 5 of 5. Click Choose and pick the blank TextEdit window again.", button: "Choose")
        let before = captures
        guard case .picked(let filter) = await pick(), await settles(filter),
              let grant = inspect(filter, expecting: .textEdit).grant else {
            report("stale_window_picked", false)
            return
        }
        report("stale_window_picked", true)
        // Without this the refusal below could pass for the wrong reason.
        report("stale_window_current_before_closing", isStillCurrent(grant))
        await ask("Now close that TextEdit window, then click Continue.", button: "Continue")
        try? await Task.sleep(for: .milliseconds(500))
        report("stale_window_refused_at_first_check", !isStillCurrent(grant))
        if await !leaves(grant) {
            // Separates a window that was never closed from a window server that still lists a closed one.
            report("stale_window_left_after_first_ask", false)
            await ask("That TextEdit window still looks open. Close it with its red button, then click Continue.",
                      button: "Continue")
            report("stale_window_left_after_second_ask", await leaves(grant))
        } else {
            report("stale_window_left_after_first_ask", true)
        }
        report("stale_window_refused_without_capture", !isStillCurrent(grant) && captures == before)
    }

    private func leaves(_ grant: Grant) async -> Bool {
        for _ in 0..<50 {
            if !onScreenWindows().contains(where: { $0.id == grant.windowID }) { return true }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return false
    }

    // MARK: Cover

    /// Window server bounds start at the top left of the primary display. AppKit starts at the bottom left.
    private func showCover(over target: CGRect) -> NSWindow? {
        guard let primary = NSScreen.screens.first?.frame else { return nil }
        let size = CGSize(width: min(160, target.width / 3), height: min(160, target.height / 3))
        let origin = NSPoint(x: target.midX - size.width / 2, y: primary.height - target.midY - size.height / 2)
        let cover = NSWindow(contentRect: NSRect(origin: origin, size: size), styleMask: .borderless,
                             backing: .buffered, defer: false)
        cover.isReleasedWhenClosed = false
        cover.isRestorable = false
        cover.ignoresMouseEvents = true
        cover.level = .floating
        cover.backgroundColor = NSColor(srgbRed: 1, green: 0, blue: 1, alpha: 1)
        cover.orderFrontRegardless()
        return cover
    }

    /// The window list is ordered front to back.
    private func coverIsAbove(_ cover: NSWindow?, grant: Grant) -> Bool {
        guard let cover else { return false }
        let list = onScreenWindows()
        guard let front = list.firstIndex(where: { $0.id == CGWindowID(cover.windowNumber) }),
              let back = list.firstIndex(where: { $0.id == grant.windowID }) else { return false }
        return front < back && grant.facts.bounds.contains(list[front].facts.bounds)
    }
}

@main
struct PickerProbe {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let probe = Probe()
        app.delegate = probe
        app.setActivationPolicy(.regular)
        withExtendedLifetime(probe) { app.run() }
    }
}
