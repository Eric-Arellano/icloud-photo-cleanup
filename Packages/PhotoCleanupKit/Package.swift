// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "PhotoCleanupKit",
    // iOS is listed although no iOS app exists yet, so that building the package for iOS
    // (`just test` does) fails on an AppKit import long before mobile-review.md needs it.
    platforms: [.macOS("27.0"), .iOS("27.0")],
    products: [
        .library(name: "PhotoCleanupKit", targets: ["PhotoCleanupKit"])
    ],
    targets: [
        .target(name: "PhotoCleanupKit"),
        .testTarget(name: "PhotoCleanupKitTests", dependencies: ["PhotoCleanupKit"]),
    ],
    swiftLanguageModes: [.v6]
)
