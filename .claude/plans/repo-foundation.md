# Repo foundation

## Context

The first plan: it lands before everything else, and leaves a repo where an agent can make a
change, check it the cheap way, and be stopped before it touches the real library. The overall
design is in [`docs/design.md`](../../docs/design.md); this plan enacts its tooling and
agent-loop decisions (§ Architecture and stack, § How the human and the agents work, § Layout,
§ Guardrails).

The agent rules have landed: `AGENTS.md`, the guardrails in `.claude/` (settings, `photos-guard.sh`
and its test, the `format-file.sh` hook and `rules/swift.md`) and the vendored skills. So have the
guard tests: the source scan in `SourceScanTests.swift` reads `Packages/`, `App/` and
`AppUITests/`, and every top-level suite in the package's tests must carry the `.noNetwork` trait,
so each new package suite starts `@Suite(.noNetwork)`. CI runs `just lint` and `just test` on
Xcode 27.2.

So has the Xcode project, `PhotoCleanup.xcodeproj`: an app target in `App/` and a UI-test target
in `AppUITests/`, both synchronized folders, with every build setting in `Config/*.xcconfig` and
`PhotoCleanupKit` wired in. The app has a placeholder window and an About screen (`AboutView`,
with a `#Preview`) showing `AppVersion.label` from the package. Without a gitignored
`Config/Local.xcconfig` the build is signed ad hoc, which is how CI builds and runs the UI test;
with it, the Personal Team signs. `AppUITests` launches only through
`XCUIApplication.launchDemo()`. `just build`, `just test` and `just test-ui` drive `xcodebuild`
with derived data in `.build/xcode`. `just test` only builds the UI tests: running them needs
macOS's Automation Mode, which asks for an admin password, so `just test-ui` runs locally only
when the human asks, and on every PR in CI. `--demo` is passed but changes nothing until PR 3.

The PRs left land in dependency order: Xcode's agent tooling, the demo library, and last the app
shell on it. Each adds to `AGENTS.md` § Where code goes the directory it creates.

Facts from [`docs/spike-findings.md`](../../docs/spike-findings.md) this plan depends on:

- **The permission is scoped to the app** when it's launched with `open`. A binary run from a
  terminal gets the terminal's permission instead, which is why no CLI touches the real library.
- **CI:** GitHub's `runs-on: xcode-27` image has Xcode 27.0, 27.1 (default) and 27.2. Pin 27.2,
  the development Mac's build. The standard label runs free for this public repo. Vision runs
  there except `RecognizeTextRequest`, so text-recognition tests skip on CI, and its scores differ
  slightly from the Mac's. FoundationModels likely doesn't run, so those tests skip.
- **Xcode's agent tooling:** `xcrun mcpbridge` exposes build, tests, preview rendering, LLDB and
  simulator tools while Xcode is open with "Allow External Agents to Use Xcode Tools" on. Xcode
  also exports a Claude Code plugin, `xcode-integration`, with that MCP config and 16 Apple
  skills (`swiftui-specialist`, `swiftui-whats-new-27`, `modernize-tests`, …).

## Decisions

- **Apple's skills aren't vendored.** Xcode refreshes them with each release. The vendored
  `test-rigor` and `prune-comments` hold no rules of their own: each applies an `AGENTS.md`
  section, so a rule changes there, not in the skill.
- **CI installs `just` and `shellcheck` with Homebrew**, because the `xcode-27` image doesn't
  ship `just`. Homebrew is already on the image and is where both come from on the development
  Mac, so this adds no new third party. Both are approved dependencies.
  *Rejected: a third-party install action, because it's one more supplier with code running in
  CI for a single binary.*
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

## PR 1: Xcode's agent tooling

- **First:** work out how the VS Code Claude Code extension loads the `xcode-integration`
  plugin's skills and MCP server (a local plugin marketplace, or an export into a gitignored
  skills folder), and record the answer in `AGENTS.md`.
- `.mcp.json` with the `xcode` server (`xcrun mcpbridge`) and `enabledMcpjsonServers` in the
  settings. Allow the read-only and build tools; ask before its run tool. `AGENTS.md` says how to
  turn on "Allow External Agents" and what works when Xcode is closed (`just`, `swift test`).
- `AGENTS.md` § Verifying a change gains the loop from `docs/design.md` § How the human and the agents
  work, cheapest check first: `swift test`; build with MCP `BuildProject`; render the affected
  `#Preview`s with `RenderPreview` and look at them; the UI test on `--demo`, in CI or when the human asks; the real library
  only when asked. Try each step on the About screen before writing it down.
- The hard rule to follow Apple's skills (`swiftui-specialist`, `swiftui-whats-new-27`,
  `modernize-tests`) lands here, once agents can load them.
- Move § How the human and the agents work out of `docs/design.md`, leaving a pointer.

## PR 2: `PhotoLibrarySource` and the demo library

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

## PR 3: App shell on the demo library

- An app window that, with `--demo`, reads from `DemoLibrary` and shows a timeline placeholder.
  Without `--demo` it shows an empty state; nothing constructs a live library until
  `library-inventory.md`.
- `#Preview`s fed by the demo library, and `just run-demo`.
- The first real UI test: it launches the demo and sees the timeline placeholder.

## Verification

- Every PR: `just lint && just test` locally, and CI green.
- PR 1: an agent builds and renders the About screen's preview through MCP.
- PR 3: the UI test passes in CI, and the rendered previews show demo content.

## Steps for the human

- Now, while the agent-guide PR is open: in the GitHub repo settings, allow squash merge only,
  and protect `main` with the CI check required. Agents can't change repo settings.
- Once, by hand: in a fresh agent session, asking to `open` the app without `--demo` gets a
  prompt, and `tccutil reset Photos` is denied.
- Now, by hand: create `Config/Local.xcconfig`, build signed with the Personal Team, launch with
  `open` from the real-library scheme, see the Photos prompt name this app, rebuild after a code
  change, and confirm it doesn't prompt again. In a fresh worktree, a signed build works without
  copying anything by hand. If Apple refuses the bundle ID on that first signed build, pick
  another before anything ships, and change it in `App.xcconfig`, `.claude/settings.json` and
  `photos-guard.sh` together.
