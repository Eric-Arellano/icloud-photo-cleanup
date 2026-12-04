import PhotoCleanupKit
import Testing

@Suite(.noNetwork)
struct AppVersionLabel {
    @Test(arguments: [
        (["CFBundleShortVersionString": "0.1", "CFBundleVersion": "7"], "Version 0.1 (7)"),
        (["CFBundleShortVersionString": "0.1"], "Version 0.1"),
        (["CFBundleVersion": "7"], "Unknown version"),
        ([:], "Unknown version"),
    ])
    func readsTheBundleKeys(infoDictionary: [String: String], expected: String) {
        #expect(AppVersion.label(infoDictionary: infoDictionary) == expected)
    }
}
