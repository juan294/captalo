import Foundation
import Testing

/// ReadingPreferencesTests (D29) deletes the disposable domain out of process
/// so cfprefsd does not rewrite it after in-process teardown.
@MainActor
func withSuite(_ body: @MainActor (UserDefaults) async throws -> Void) async throws {
    let name = "com.thecreativetoken.captalo.tests." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: name))
    defer {
        let delete = Process()
        delete.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        delete.arguments = ["delete", name]
        delete.standardOutput = FileHandle.nullDevice
        delete.standardError = FileHandle.nullDevice
        do {
            try delete.run()
            delete.waitUntilExit()
        } catch {
            Issue.record(error)
        }
        let plist = FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Preferences/\(name).plist")
        if FileManager.default.fileExists(atPath: plist.path) {
            do {
                try FileManager.default.removeItem(at: plist)
            } catch {
                Issue.record(error)
            }
        }
        #expect(!FileManager.default.fileExists(atPath: plist.path), "disposable plist left behind")
    }
    try await body(defaults)
}
