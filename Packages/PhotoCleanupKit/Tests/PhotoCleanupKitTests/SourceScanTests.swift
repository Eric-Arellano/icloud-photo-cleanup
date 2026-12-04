// The source scan: the code-side guard of three hard rules in AGENTS.md.
//
// Nothing deletes or edits a photo. PhotoKit can, so the only `performChanges` call lives in
// `PhotoKitAlbumWriter`, which uses only `PHAssetCollectionChangeRequest` (create the album, add
// assets, remove assets). Every other way to change an asset is banned in the package and the app.
//
// Nothing leaves the device. The package names no networking API at all, which also closes the
// gap the `.noNetwork` trait leaves for sessions built from their own configuration.
//
// No test reaches the network. Every top-level suite in the package's tests carries `.noNetwork`,
// and a free-standing `@Test` can't, so it's banned.
// *Rejected: one root suite that every suite extends, because forgetting the extension fails
// nothing.*
//
// The scan is textual and matches whole identifiers, in comments and strings too, so a ban can't
// be dodged by where it's written. This file has to name every ban, so the bans skip it.

import Foundation
import Testing

struct Violation: Equatable, Sendable, CustomStringConvertible {
    let path: String
    let line: Int
    let problem: String

    var description: String { "\(path):\(line): \(problem)" }
}

struct Ban: Sendable {
    enum Scope { case everywhere, package }

    let name: String
    var scope = Scope.everywhere
    // File names, not paths, so moving the file within its target keeps the exemption.
    var allowedIn: Set<String> = []

    func applies(to path: String) -> Bool {
        let fileName = path.split(separator: "/").last.map(String.init) ?? path
        guard !allowedIn.contains(fileName) else { return false }
        return scope == .everywhere || path.hasPrefix("Packages/")
    }
}

let writer: Set = ["PhotoKitAlbumWriter.swift"]

let bans = [
    Ban(name: "deleteAssets"),
    Ban(name: "deleteAssetCollections"),
    Ban(name: "PHAssetChangeRequest"),
    // A subclass of PHAssetChangeRequest, which a whole-identifier match wouldn't catch.
    Ban(name: "PHAssetCreationRequest"),
    Ban(name: "PHContentEditingOutput"),
    Ban(name: "creationRequestForAsset"),
    Ban(name: "performChanges", allowedIn: writer),
    Ban(name: "performChangesAndWait", allowedIn: writer),
    Ban(
        name: "URLSession", scope: .package, allowedIn: ["NoNetwork.swift", "NoNetworkTests.swift"]),
    Ban(name: "NWConnection", scope: .package),
    Ban(name: "import Network", scope: .package),
]

func identifiers(in line: Substring) -> [Substring] {
    line.split { !($0.isLetter || $0.isNumber || $0 == "_") }
}

func bannedUses(in source: String, path: String) -> [Violation] {
    let applicable = bans.filter { $0.applies(to: path) }
    return source.split(separator: "\n", omittingEmptySubsequences: false).enumerated().flatMap {
        index, line in
        let tokens = identifiers(in: line)
        return
            applicable
            .filter { ban in
                let banned = identifiers(in: Substring(ban.name))
                return tokens.indices.contains { tokens[$0...].starts(with: banned) }
            }
            .map { Violation(path: path, line: index + 1, problem: $0.name) }
    }
}

// swift-format puts top-level declarations at column 0 and indents nested ones, so a line that
// starts with the attribute is a top-level one.
func unguardedSuites(in source: String, path: String) -> [Violation] {
    guard path.hasPrefix("Packages/"), path.contains("/Tests/") else { return [] }
    let lines = source.split(separator: "\n", omittingEmptySubsequences: false)
    return lines.indices.compactMap { index in
        let line = lines[index]
        if line.hasPrefix("@Test") {
            return Violation(path: path, line: index + 1, problem: "top-level @Test")
        }
        guard line.hasPrefix("@Suite") else { return nil }
        // A wrapped attribute opens on its own line and closes on a line starting with `)`.
        let attribute =
            line.hasSuffix("(")
            ? [line] + lines[(index + 1)...].prefix { !$0.hasPrefix(")") } : [line]
        guard !attribute.contains(where: { identifiers(in: $0).contains("noNetwork") }) else {
            return nil
        }
        return Violation(path: path, line: index + 1, problem: "@Suite without .noNetwork")
    }
}

@Suite(.noNetwork)
struct SourceScan {
    static let repoRoot = URL(filePath: #filePath)
        .deletingLastPathComponent()  // PhotoCleanupKitTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // PhotoCleanupKit
        .deletingLastPathComponent()  // Packages
        .deletingLastPathComponent()

    static func relativePath(of url: URL) -> String {
        String(url.standardizedFileURL.path().dropFirst(repoRoot.standardizedFileURL.path().count))
    }

    static func swiftFiles() -> [URL] {
        ["Packages", "App", "AppUITests"].flatMap { directory in
            let enumerator = FileManager.default.enumerator(
                at: repoRoot.appending(path: directory),
                includingPropertiesForKeys: nil,
                options: .skipsHiddenFiles  // .build and .swiftpm
            )
            return (enumerator?.allObjects ?? [])
                .compactMap { $0 as? URL }
                .filter { $0.pathExtension == "swift" }
        }
    }

    @Test func repoHasNoViolations() throws {
        let ownPath = Self.relativePath(of: URL(filePath: #filePath))
        let files = Self.swiftFiles().map { (path: Self.relativePath(of: $0), url: $0) }
        // Proves the scan reached the sources rather than passing on an empty list.
        try #require(files.contains { $0.path == ownPath })

        let found = try files.flatMap { file in
            let source = try String(contentsOf: file.url, encoding: .utf8)
            let bans = file.path == ownPath ? [] : bannedUses(in: source, path: file.path)
            return bans + unguardedSuites(in: source, path: file.path)
        }
        #expect(found == [])
    }

    @Suite struct BannedUses {
        @Test(arguments: [
            (
                "PHAssetChangeRequest.deleteAssets(assets)",
                "App/Cleanup.swift",
                [
                    Violation(path: "App/Cleanup.swift", line: 1, problem: "deleteAssets"),
                    Violation(path: "App/Cleanup.swift", line: 1, problem: "PHAssetChangeRequest"),
                ]
            ),
            (
                "// Never call deleteAssets here.",
                "Packages/PhotoCleanupKit/Sources/PhotoCleanupKit/Notes.swift",
                [
                    Violation(
                        path: "Packages/PhotoCleanupKit/Sources/PhotoCleanupKit/Notes.swift",
                        line: 1,
                        problem: "deleteAssets"
                    )
                ]
            ),
            ("try await library.performChanges {", "App/Library/PhotoKitAlbumWriter.swift", []),
            (
                "try await library.performChanges {",
                "App/Library/AlbumView.swift",
                [Violation(path: "App/Library/AlbumView.swift", line: 1, problem: "performChanges")]
            ),
            (
                "let deleteAssetsCount = 0\nlet configuration: URLSessionConfiguration",
                "Packages/PhotoCleanupKit/Sources/PhotoCleanupKit/Counts.swift",
                []
            ),
            ("let session = URLSession.shared", "App/Feedback.swift", []),
            (
                "import Network\n\nlet session = URLSession.shared",
                "Packages/PhotoCleanupKit/Sources/PhotoCleanupKit/Upload.swift",
                [
                    Violation(
                        path: "Packages/PhotoCleanupKit/Sources/PhotoCleanupKit/Upload.swift",
                        line: 1,
                        problem: "import Network"
                    ),
                    Violation(
                        path: "Packages/PhotoCleanupKit/Sources/PhotoCleanupKit/Upload.swift",
                        line: 3,
                        problem: "URLSession"
                    ),
                ]
            ),
        ])
        func reportsEachBanByLine(source: String, path: String, expected: [Violation]) {
            #expect(bannedUses(in: source, path: path) == expected)
        }
    }

    @Suite struct UnguardedSuites {
        static let path = "Packages/PhotoCleanupKit/Tests/PhotoCleanupKitTests/SampleTests.swift"

        @Test(arguments: [
            (
                """
                @Suite(.noNetwork)
                struct Sample {
                    @Suite struct Nested {}
                }
                """,
                []
            ),
            (
                """
                @Suite(
                    "A display name long enough to wrap",
                    .noNetwork
                )
                struct Sample {}
                """,
                []
            ),
            (
                """
                @Suite struct Sample {
                    @Suite(.noNetwork) struct Nested {}
                }
                """,
                [Violation(path: path, line: 1, problem: "@Suite without .noNetwork")]
            ),
            (
                "@Test func sample() {}",
                [Violation(path: path, line: 1, problem: "top-level @Test")]
            ),
        ])
        func reportsSuitesWithoutTheTrait(source: String, expected: [Violation]) {
            #expect(unguardedSuites(in: source, path: Self.path) == expected)
        }

        @Test func ignoresFilesOutsideThePackageTests() {
            #expect(unguardedSuites(in: "@Test func sample() {}", path: "App/Sample.swift") == [])
        }
    }
}
