import SwiftUI

@main
struct PhotoCleanupApp: App {
    var body: some Scene {
        WindowGroup {
            Text("Nothing to review yet.")
                .frame(minWidth: 480, minHeight: 320)
        }
        .commands {
            CommandGroup(replacing: .appInfo) {
                AboutButton()
            }
        }

        Window("About PhotoCleanup", id: AboutView.windowID) {
            AboutView()
        }
        .windowResizability(.contentSize)
        .commandsRemoved()
    }
}

private struct AboutButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("About PhotoCleanup") {
            openWindow(id: AboutView.windowID)
        }
    }
}
