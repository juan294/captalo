import CaptaloCore
import Testing
@testable import Captalo

@Suite(.timeLimit(.minutes(1)))
struct AccessibilityAdapterTests {
    @Test func nonElementReferenceIsAnError() {
        let adapter = AccessibilityAdapter()
        let ref = ElementRef("synthetic non-element")
        let range = AXTextRange(location: 0, length: 1)
        expectError(adapter.selectedText(ref))
        expectError(adapter.selectedTextRange(ref))
        expectError(adapter.string(for: range, in: ref))
        expectError(adapter.textMarkerSelection(ref))
    }

    private func expectError<T>(_ read: AXRead<T>, sourceLocation: SourceLocation = #_sourceLocation) {
        guard case .error = read else {
            Issue.record("Expected an Accessibility error for a non-element", sourceLocation: sourceLocation)
            return
        }
    }
}
