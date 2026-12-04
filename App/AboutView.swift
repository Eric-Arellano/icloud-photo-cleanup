import PhotoCleanupKit
import SwiftUI

struct AboutView: View {
    static let windowID = "about"

    var infoDictionary = Bundle.main.infoDictionary ?? [:]

    var body: some View {
        VStack(spacing: 8) {
            Text("PhotoCleanup")
                .font(.title)
            Text(AppVersion.label(infoDictionary: infoDictionary))
                .foregroundStyle(.secondary)
            Text("Sorts and ranks your photos. You make every decision.")
        }
        .padding(32)
    }
}

#Preview {
    AboutView(infoDictionary: ["CFBundleShortVersionString": "0.1", "CFBundleVersion": "7"])
}
