# Repo foundation

## Context

The first plan: it lands before everything else, and leaves a repo where an agent can make a
change, check it the cheap way, and be stopped before it touches the real library. The overall
design is in [`docs/design.md`](../../docs/design.md); this plan enacts its tooling and
agent-loop decisions (§ Architecture and stack, § How you and the agents work, § Layout,
§ Guardrails).

Facts from [`docs/spike-findings.md`](../../docs/spike-findings.md) this plan depends on:

- **Signing decides whether the Photos permission survives a rebuild.** Ad-hoc signing re-prompts
  on every build; the free Personal Team's Apple Development certificate keeps the grant across
  rebuilds. Setup gotchas for the README: signing in to Xcode doesn't create the certificate
  (Settings › Accounts › Manage Certificates › + › Apple Development), and the certificate stays
  invalid until Apple's WWDR G3 intermediate is in the login keychain.
- **The permission is scoped to the app** when it's launched with `open`. A binary run from a
  terminal gets the terminal's permission instead, which is why no CLI touches the real library.
- **CI:** GitHub's `runs-on: xcode-27` image has Xcode 27.0, 27.1 (default) and 27.2. Pin 27.2,
  the development Mac's build. **Open:** whether the standard label is free for public repos, and
  whether Vision runs on the runner. FoundationModels likely doesn't, so those tests skip.
- **Xcode's agent tooling:** `xcrun mcpbridge` exposes build, tests, preview rendering, LLDB and
  simulator tools while Xcode is open with "Allow External Agents to Use Xcode Tools" on. Xcode
  also exports a Claude Code plugin, `xcode-integration`, with that MCP config and 16 Apple
  skills (`swiftui-specialist`, `swiftui-whats-new-27`, `modernize-tests`, …).

## Decisions

- **One Xcode project plus a local Swift package.** All logic goes in `PhotoCleanupKit`, which
  has no AppKit, so it carries over to iOS. The app target holds views, `@main`, and the live
  PhotoKit adapters. `swift test` on the package is the fast loop.
  *Rejected: SwiftPM-only with a bundling script (the spike's approach), because Xcode's MCP
  tools, previews, automatic signing and the iOS target all assume a project. Rejected:
  XcodeGen/Tuist, to revisit only if `project.pbxproj` churn becomes a problem.*
- **Synchronized folders and `.xcconfig` files**, so adding a file never touches
  `project.pbxproj` and build settings are reviewable text.
- **The public repo carries no team ID.** `DEVELOPMENT_TEAM` lives in a gitignored
  `Config/Local.xcconfig`; an `.example` is committed. CI builds with `CODE_SIGNING_ALLOWED=NO`.
- **The bundle ID is reverse-DNS with no personal name, and never changes**, because the Photos
  permission is keyed to it plus the certificate.
- **App Sandbox on, with only the Photos library entitlement.** No network entitlement.
- **Apple's skills aren't vendored.** Xcode refreshes them with each release. The author's
  sibling skills (plan-adopt, plan-advance, test-rigor, prune-comments) are.
- **Swift 6 language mode, strict concurrency, `@Observable`**, and no new `ObservableObject`.
- **Every library access goes through `PhotoLibrarySource`**, with `DemoLibrary` backing
  previews, UI tests, CI and agents' manual checks (`--demo`). In demo mode the app never
  constructs `PhotoKitLibrary`, so it never asks for the Photos permission.

## PR 1: Project skeleton and agent guardrails

- **First:** work out how the VS Code Claude Code extension loads the `xcode-integration`
  plugin's skills and MCP server (a local plugin marketplace, or an export into a gitignored
  skills folder), and record the answer in `AGENTS.md`.
- Create the macOS App project from Xcode's template (SwiftUI, Swift Testing, UI tests), either
  by hand in Xcode or by the agent through MCP `XcodeNewProject`. Convert it to synchronized
  folders and move build settings into `Config/*.xcconfig`.
- Settings: App Sandbox and Hardened Runtime on; only the Photos library entitlement;
  `NSPhotoLibraryUsageDescription`; macOS 27 deployment target. Verify that iCloud downloads
  through PhotoKit work without `com.apple.security.network.client`.
- `Packages/PhotoCleanupKit` (Swift 6, strict concurrency, no AppKit), wired into the app, with
  an About screen showing the version.
- The guard tests, each with a test of its own:
  - a network kill switch: package tests run under a trait that installs a `URLProtocol` failing
    every request;
  - a source scan that fails on `deleteAssets`, `deleteAssetCollections`,
    `PHAssetChangeRequest`, `PHContentEditingOutput`, `creationRequestForAsset`, and any
    `performChanges` outside `PhotoKitAlbumWriter`.
- `AGENTS.md` (the hard rules from `docs/design.md` § Guardrails, plus comments, docs, testing
  philosophy, PR sizing and Off limits adapted from the sibling repos), and
  `.claude/rules/swift.md` (Swift 6 idioms, `@Observable`, SwiftData via the `Store` API, Swift
  Testing, where things live).
- `.claude/settings.json` adapted from the siblings: allow `just`, `swift build/test` and
  `xcodebuild`; ask before `open` of the built app; deny `Read` of `~/Pictures/**` and the app's
  container.
- `.mcp.json` with the `xcode` server, and `AGENTS.md` instructions for Xcode's "Allow External
  Agents" setting.
- Hooks:
  - `format-file.sh` (PostToolUse): `.swift` files get `swift format --in-place`;
  - `photos-guard.sh` (PreToolUse, Bash): **denies** `osascript` that mentions Photos and
    `tccutil`, and **asks** before launching the built app without `--demo`. A test feeds it
    sample commands.
- Vendored sibling skills, copied with `command cp`.
- `Justfile`: `just test` (`swift test` + `xcodebuild test`), `just lint`
  (`swift format lint --strict`), `just build`, `just run-demo`. `.swift-format`.
- README: grow the stub into what it does and never does, setup (the certificate and the WWDR G3
  gotcha, the Photos permission, Apple Intelligence for the judge), and how to run it.
- `.gitignore`: check the entries added at repo creation against what the template generates.
- `ci.yml`: `runs-on: xcode-27`, Xcode 27.2 selected explicitly, actions SHA-pinned with version
  comments, `contents: read`, cancel-in-progress only for PRs. It runs `just lint`, `swift test`
  and `xcodebuild build test` unsigned. Settle the two **Open** CI questions above.
  `dependabot.yml` (swift and github-actions, grouped).
- Move what this PR enacts out of `docs/design.md` (§ How you and the agents work, the tooling
  bullets, § Guardrails) into `AGENTS.md` and comments, leaving a pointer.

## PR 2: App shell and the demo library

- The `PhotoLibrarySource` protocol (fetch assets, adjustment info, album membership, cloud IDs,
  change tokens, images) and `DemoLibrary`, seeded and generated with Core Graphics. It includes:
  - bursts;
  - near-duplicate runs with one blurred frame;
  - screenshot- and document-like images with text;
  - favorites;
  - a camera-adjusted, a person-edited and a legacy-edited asset;
  - a session that crosses midnight on a month's last day.
- An app window with `--demo`, `#Preview`s fed by the demo library, and the first UI test: it
  launches the demo and sees the timeline placeholder. `just run-demo`.

## Verification

- Every PR: `just lint && just test`, and CI green on `xcode-27`.
- PR 1, by hand: build signed with the Personal Team, launch with `open`, see the Photos prompt
  name this app, rebuild after a code change, and confirm it doesn't prompt again.
- PR 2: the UI test passes, and the rendered previews show demo content.
