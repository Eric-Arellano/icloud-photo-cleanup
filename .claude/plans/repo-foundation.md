# Repo foundation

## Context

The first plan: it lands before everything else, and leaves a repo where an agent can make a
change, check it the cheap way, and be stopped before it touches the real library. The overall
design is in [`docs/design.md`](../../docs/design.md); this plan enacts its tooling and
agent-loop decisions (§ Architecture and stack, § How you and the agents work, § Layout,
§ Guardrails).

The agent rules have landed: `AGENTS.md`, the guardrails in `.claude/` (settings, `photos-guard.sh`
and its test), the vendored skills, a `Justfile` whose `lint` and `test` cover only the hooks, and
CI running them on `xcode-27`. The PRs left land in dependency order: the package, the guard tests,
the Xcode project, Xcode's agent tooling, and last the demo library and the app shell on it. Each
adds to `AGENTS.md` § Where code goes the directory it creates.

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
  `Config/Local.xcconfig`; an `.example` is committed. CI builds unsigned.
- **The bundle ID is `dev.icloud-photo-cleanup.PhotoCleanup`, and never changes**, because the
  Photos permission is keyed to it plus the certificate. `.claude/settings.json` and
  `photos-guard.sh` already name the app's container by it. Xcode registers it with Apple on the
  first signed build; if it turns out to be taken there, pick another before anything ships and
  change all three.
- **App Sandbox on, with only the Photos library entitlement.** No network entitlement. Whether
  iCloud downloads work without `com.apple.security.network.client` can only be checked once code
  requests a network image, so that check moves to `library-inventory.md` PR 3.
- **Apple's skills aren't vendored.** Xcode refreshes them with each release. The vendored
  `test-rigor` and `prune-comments` hold no rules of their own: each applies an `AGENTS.md`
  section, so a rule changes there, not in the skill.
- **CI installs `just` and `shellcheck` with Homebrew**, because the `xcode-27` image doesn't
  ship `just`. Homebrew is already on the image and is where both come from on the development
  Mac, so this adds no new third party. Both are approved dependencies.
  *Rejected: a third-party install action, because it's one more supplier with code running in
  CI for a single binary.*
- **Swift 6 language mode, strict concurrency, `@Observable`**, and no new `ObservableObject`.
- **Every library access goes through `PhotoLibrarySource`**, with `DemoLibrary` backing
  previews, UI tests, CI and agents' manual checks (`--demo`). In demo mode the app never
  constructs `PhotoKitLibrary`, so it never asks for the Photos permission.
- **The default way to run the app is the demo.** The shared scheme's Run action passes `--demo`,
  so ⌘R, `xcodebuild` and Xcode's MCP run tool all get the demo unless someone picks the second
  scheme, which runs on the real library. A Bash hook alone can't see a launch that doesn't go
  through Bash.
- **CI is one workflow, `.github/workflows/ci.yml`, grown by each PR.** Actions are SHA-pinned with version
  comments, `contents: read`, a `timeout-minutes` on every job, and cancel-in-progress only for
  PRs, as in the siblings. `just` recipes are the one definition of each check, and CI calls them
  rather than repeating the commands.

## PR 1: Swift package, formatting and CI on macOS

- `Packages/PhotoCleanupKit`: `Package.swift` with Swift 6 language mode, macOS 27 (and iOS 27,
  so an AppKit import fails to build), and one placeholder test so `swift test` has something to
  run. PR 2 adds the first real tests.
- `.swift-format`, settled once so formatting churn never shows up in review: line length,
  indentation and the rules that differ from the defaults, each with a comment saying why.
- `.claude/hooks/format-file.sh` (PostToolUse): `.swift` files get `swift format --in-place`.
  Like the Anki hook, it always exits 0, and `just lint` is the gate.
- `.claude/rules/swift.md`, scoped to `**/*.swift`, which the vendored `test-rigor` already
  loads: Swift 6 idioms, `@Observable`, Swift Testing over XCTest, `@MainActor` only where a view
  needs it, and where things live. It points to Apple's skills rather than restating them.
- `Justfile`: `test` adds `swift test --package-path Packages/PhotoCleanupKit`; `lint` adds
  `swift format lint --strict --recursive`.
- **CI:** before `just lint` and `just test`, select Xcode 27.2 explicitly (`xcode-select`, with
  the path checked against the image) and print `swift --version` so a mismatch shows in the log.
  Settle whether Vision runs on the runner: a throwaway CI step runs one
  Vision request and is removed before merge, and the answer goes in `docs/spike-findings.md`.
- README: how to run `just test` and `just lint`.

## PR 2: Guard tests

Each guard gets its own test that proves it fails when it should.

- **The source scan** (a package test that reads the repo's Swift files from `#filePath`):
  - fails on `deleteAssets`, `deleteAssetCollections`, `PHAssetChangeRequest`,
    `PHContentEditingOutput`, `creationRequestForAsset`, and any `performChanges` outside
    `PhotoKitAlbumWriter`, in both `Packages/` and `App/`;
  - fails on `URLSession`, `NWConnection` and `import Network` in the package, so the package has
    no path off the device to begin with;
  - matches whole identifiers, skips its own file (which has to name them all), and reports file
    and line.
  - Its test runs the matcher on sample sources: a violation, one inside the writer, and one in a
    comment, where it must still fail.
- **The network kill switch:** a Swift Testing trait (`TestScoping`) that registers a `URLProtocol`
  failing every request.
  - It registers once and never unregisters, because registration is process-wide and tests run
    in parallel.
  - `URLProtocol.registerClass` reaches `URLSession.shared` but not a session built from its own
    configuration, which is why the scan bans `URLSession` in the package outright.
  - **Open:** how the trait reaches every test. Swift Testing has no global trait. The two options:
    one root suite that every suite nests in through extensions, or a check in the source scan
    that every top-level `@Suite` carries the trait. Pick the one that's harder to forget.
  - Its test makes a request through `URLSession.shared` and expects the failure.
- Move the matching bullets of `docs/design.md` § Guardrails into these tests' file headers.

## PR 3: The Xcode project and signing

- Create the macOS App project from Xcode's template (SwiftUI, Swift Testing, UI tests), by hand
  in Xcode. Convert it to synchronized folders, move build settings into `Config/Base.xcconfig`
  and `Config/App.xcconfig`, and add `Config/Local.xcconfig.example`. Delete the template's
  boilerplate tests.
- Settings: App Sandbox and Hardened Runtime on, only the Photos library entitlement,
  `NSPhotoLibraryUsageDescription`, the macOS 27 deployment target and the bundle ID (see
  Decisions).
  Each `.xcconfig` setting that a later change could plausibly undo gets a comment on why.
- Two shared schemes: `PhotoCleanup`, whose Run passes `--demo`, and `PhotoCleanup (Real
  library)`, which doesn't. Until PR 5, `--demo` changes nothing, because nothing reads the
  library yet.
- `PhotoCleanupKit` wired in, with an About screen that shows the version.
- `AppUITests` with one launch test through a `launchDemo()` helper, the only way UI tests launch
  the app, so CI proves UI tests run on the runner well before PR 6.
- `Justfile`: `build`, and `test` adds `xcodebuild test`. CI adds `xcodebuild build test`
  unsigned. **Open:** whether `CODE_SIGNING_ALLOWED=NO` lets the UI-test runner launch on macOS,
  or it needs ad-hoc signing (`CODE_SIGN_IDENTITY=-`). Find out in CI, not locally.
- `.gitignore`: check the entries added at repo creation against what the template generates.
- README: setup (the certificate and the WWDR G3 gotcha, `Local.xcconfig`, the Photos permission,
  the two schemes) and how to run it.
- Move what this PR enacts out of `docs/design.md` § Architecture and stack (project setup,
  sandbox) into the xcconfig comments and the README.

## PR 4: Xcode's agent tooling

- **First:** work out how the VS Code Claude Code extension loads the `xcode-integration`
  plugin's skills and MCP server (a local plugin marketplace, or an export into a gitignored
  skills folder), and record the answer in `AGENTS.md`.
- `.mcp.json` with the `xcode` server (`xcrun mcpbridge`) and `enabledMcpjsonServers` in the
  settings. Allow the read-only and build tools; ask before its run tool. `AGENTS.md` says how to
  turn on "Allow External Agents" and what works when Xcode is closed (`just`, `swift test`).
- `AGENTS.md` § Verifying a change gains the loop from `docs/design.md` § How you and the agents
  work, cheapest check first: `swift test`; build with MCP `BuildProject`; render the affected
  `#Preview`s with `RenderPreview` and look at them; the UI test on `--demo`; the real library
  only when asked. Try each step on the About screen before writing it down.
- The hard rule to follow Apple's skills (`swiftui-specialist`, `swiftui-whats-new-27`,
  `modernize-tests`) lands here, once agents can load them.
- Move § How you and the agents work out of `docs/design.md`, leaving a pointer.

## PR 5: `PhotoLibrarySource` and the demo library

Package only, so review can focus on the protocol's shape, which every later plan builds on.

- The `PhotoLibrarySource` protocol: fetch assets, adjustment info, album membership, cloud IDs,
  change tokens, images. Its shape follows what the spike measured (bulk cloud-ID mapping, bursts
  only with all burst assets included), and `library-inventory.md` PR 2 may still reshape it when
  `PhotoKitLibrary` meets the real API.
- `DemoLibrary`: seeded and deterministic, images drawn with Core Graphics. It includes:
  - bursts;
  - near-duplicate runs with one blurred frame;
  - screenshot- and document-like images with text;
  - favorites;
  - a camera-adjusted, a person-edited and a legacy-edited asset;
  - a session that crosses midnight on a month's last day.
- Tests: the same seed gives the same library, and each scenario above is present.

## PR 6: App shell on the demo library

- An app window that, with `--demo`, reads from `DemoLibrary` and shows a timeline placeholder.
  Without `--demo` it shows an empty state; nothing constructs a live library until
  `library-inventory.md`.
- `#Preview`s fed by the demo library, and `just run-demo`.
- The first real UI test: it launches the demo and sees the timeline placeholder.

## Verification

- Every PR: `just lint && just test` locally, and CI green.
- PR 2: each guard's own test fails when its guard is removed (check this once, by hand).
- PR 3, by hand: build signed with the Personal Team, launch with `open` from the real-library
  scheme, see the Photos prompt name this app, rebuild after a code change, and confirm it doesn't
  prompt again. In a fresh worktree, a signed build works without copying anything by hand.
- PR 4: an agent builds and renders the About screen's preview through MCP.
- PR 6: the UI test passes, and the rendered previews show demo content.

## Steps for you

- Now, while the agent-guide PR is open: in the GitHub repo settings, allow squash merge only,
  and protect `main` with the CI check required. Agents can't change repo settings. Its first CI
  run also settles the **Open** question above on whether `xcode-27` is free for a public repo.
- Once, by hand: in a fresh agent session, asking to `open` the app without `--demo` gets a
  prompt, and `tccutil reset Photos` is denied.
- Before PR 3: Xcode signed in, with the Apple Development certificate and WWDR G3 installed
  (already done on this Mac).
