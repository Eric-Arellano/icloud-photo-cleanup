import XCTest

extension XCUIApplication {
    // The only way a UI test launches the app. With --demo it never constructs PhotoKitLibrary, so
    // it never asks for the Photos permission or reads the real library (AGENTS.md § Hard rules).
    @MainActor
    static func launchDemo() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--demo"]
        app.launch()
        return app
    }
}
