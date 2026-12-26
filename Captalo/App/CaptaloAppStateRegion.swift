import AppKit
import CaptaloCore
import CaptaloOCR
import CoreGraphics

extension CaptaloAppState {
    /// The read-region shortcut (plan phase 5, unit 5C). A region press is a
    /// pending input: it never touches the playing reading; only text that
    /// was recognized successfully replaces it.
    func readRegion() {
        guard pressCanSpeak() else { return }
        refreshScreenRecording()
        if SetupState.regionPressRequirement(setupEnvironment) == .screenRecording {
            // Requested only from a region press or the settings row (owner decision 8).
            requestScreenRecording(openSettingsIfRequested: false)
            if !screenRecordingGranted {
                onSetupRequired?()
                return
            }
        }
        let reader = regionReader
        let overlay = RegionOverlayController()
        let accessibility = self.accessibility
        let requests = self.requests
        // Ordered at the press, before the source lookup (VAL-01).
        let ticket = requests.reservePress()
        Task.detached { [state = self] in
            let source = accessibility.currentSourceOrNone()
            await requests.submit(ticket, kind: .region, source: source) { token in
                // A newer press cancels this input: the overlay closes as a cancel.
                let result = await withTaskCancellationHandler {
                    await overlay.select()
                } onCancel: {
                    Task { @MainActor in overlay.cancel() }
                }
                return await state.captureRegion(token, result, read: reader.read)
            }
        }
    }

    nonisolated func captureRegion(
        _ token: InputToken, _ result: RegionOverlayController.Outcome,
        read: @Sendable (InputToken, RegionSelection) async -> CaptureOutcome
    ) async -> CaptureOutcome {
        let outcome: CaptureOutcome
        switch result {
        case let .selected(selection):
            outcome = await read(token, selection)
        case .cancelled: return .cancelled
        case .escapeUnavailable:
            outcome = .failed(.overlayUnavailable)
            PrivacyLog.record(RegionReader.event(for: outcome, elapsed: token.startedAt.duration(to: .now)))
        }
        await recordRegionOutcome(outcome, for: token)
        return outcome
    }

    /// A newer press, Stop or Quit can arrive while a result waits for the main actor.
    func recordRegionOutcome(_ outcome: CaptureOutcome, for token: InputToken) {
        guard requests.isCurrent(token) else { return }
        if outcome == .failed(.overlayUnavailable) { refreshAccessibilityPermission() }
        ocrFailures.record(outcome)
        if case let .failed(failure) = outcome, OcrFailureCounter.threshold(for: failure) == 1 {
            onSetupRequired?()
        }
    }

    static let regionTimeoutAdvice = "A recent region took too long. Wait a moment, then draw it again."

    /// A timeout gives passive advice immediately without changing the recognition streak.
    var regionFailureNotice: String? {
        if ocrFailures.lastCategory == .ocrTimedOut { return Self.regionTimeoutAdvice }
        return switch ocrFailures.surfacedCategory {
        case .overlayUnavailable?: "The region overlay could not open because Cáptalo could not watch for Esc. Check the Accessibility permission, then try again."
        case .captureTimedOut?: "The screenshot for the last region reading did not arrive. If macOS asks whether Cáptalo may access your screen, answer it first: region presses do nothing until you do. Then press the region shortcut again."
        case .ocrFailed?: "Recent region readings could not be recognized."
        default: nil
        }
    }

    func refreshScreenRecording() {
        let granted = CGPreflightScreenCaptureAccess()
        if granted != screenRecordingGranted { screenRecordingGranted = granted }
    }

    func requestScreenRecording(openSettingsIfRequested: Bool = true) {
        guard !screenRecordingGranted else { return }
        let firstRequest = screenRecordingRequest == .never
        screenRecordingRequest.record(in: defaults)
        if firstRequest {
            CGRequestScreenCaptureAccess()
            refreshScreenRecording()
        } else if openSettingsIfRequested,
                  let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    nonisolated static func makeRegionReader(requests: RequestCoordinator) -> RegionReader {
        RegionReader(capturer: ScreenRegionCapturer(), recognizer: VisionRecognizer(),
                     isCurrent: { requests.isCurrent($0) })
    }
}
