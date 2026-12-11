import AppKit
import CaptaloCore
import Testing
@testable import Captalo

@MainActor
private final class FakeKeyTap: KeyEventTap {
    var canInstall = true
    var escapeDown = false
    private(set) var installs = 0
    private(set) var removals = 0
    private var handler: (@MainActor (KeyEvent) -> Bool)?

    func install(_ handler: @escaping @MainActor (KeyEvent) -> Bool) -> Bool {
        installs += 1
        guard canInstall else { return false }
        self.handler = handler
        return true
    }

    func remove() {
        removals += 1
        handler = nil
    }

    func isEscapeDown() -> Bool { escapeDown }

    func sendEscape(_ phase: KeyEvent.Phase) -> Bool {
        handler?(KeyEvent(phase: phase, keyCode: KeyEvent.escapeKeyCode)) ?? false
    }
}

// These tests share the screen notification, windows and cursor stack.
@MainActor
@Suite(.serialized, .timeLimit(.minutes(1)))
struct RegionOverlayControllerTests {
    private let tap = FakeKeyTap()

    @Test func tapUnavailableShowsNoPanel() async {
        tap.canInstall = false
        let controller = RegionOverlayController(makeTap: { tap })
        let outcome = await controller.select()
        #expect(tap.installs == 1)
        #expect(controller.panels.isEmpty)
        guard case .escapeUnavailable = outcome else {
            Issue.record("Expected an unavailable Escape tap")
            return
        }
    }

    @Test func cancelBeforeSelectCreatesNoTap() async {
        var creations = 0
        let controller = RegionOverlayController {
            creations += 1
            return tap
        }
        controller.cancel()
        let outcome = await controller.select()
        #expect(creations == 0)
        guard case .cancelled = outcome else {
            Issue.record("Expected cancellation before selection")
            return
        }
    }

    @Test func onePanelPerScreen() async throws {
        try await withOpenOverlay { controller in
            #expect(controller.panels.count == NSScreen.screens.count)
            controller.cancel()
        }
    }

    @Test func screenChangeCancelsAndTearsDown() async throws {
        try await withOpenOverlay { _ in
            NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        }
        #expect(tap.removals == 1)
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        #expect(tap.removals == 1)
    }

    @Test func escapeCancelsAndContainsTheKey() async throws {
        tap.escapeDown = true
        try await withOpenOverlay { _ in
            #expect(tap.sendEscape(.down))
        }
        #expect(tap.removals == 0)
        tap.escapeDown = false
        #expect(tap.sendEscape(.up))
        #expect(tap.removals == 1)
    }

    @Test func supersededWhileOpenCancels() async throws {
        try await withOpenOverlay { $0.cancel() }
    }

    private func withOpenOverlay(_ action: (RegionOverlayController) -> Void) async throws {
        let controller = RegionOverlayController(makeTap: { tap })
        let selection = Task { await controller.select() }
        defer { controller.cancel() }
        try await waitForPanels { !controller.panels.isEmpty }
        action(controller)
        try await waitForPanels { controller.panels.isEmpty }
        let outcome = await selection.value
        guard case .cancelled = outcome else {
            Issue.record("Expected the open overlay to cancel")
            return
        }
    }

    private func waitForPanels(_ ready: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(2)
        while !ready() && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(ready(), "Timed out waiting for overlay panels")
    }
}
