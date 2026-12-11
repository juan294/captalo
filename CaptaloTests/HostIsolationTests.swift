import Foundation
import Testing
@testable import Captalo

@Suite(.timeLimit(.minutes(1)))
struct HostIsolationTests {
    @Test func startupDidNotRun() {
        #expect(CaptaloApplicationDelegate.launchMode == .testHost)
        #expect(!CaptaloAppState.didInitializeShared, "startup initialized shared app state in the test host")
    }

    @Test func hostIsTheTestBuild() {
        let path = Bundle.main.bundleURL.standardizedFileURL.path
        #expect(path.hasSuffix("/.local/build/DerivedData-tests/Build/Products/Debug/Captalo.app"))
    }
}
