# iCloud Photos cleanup

A native Mac app (and later iPhone/iPad) for working through a large iCloud Photos backlog in
short sessions. It sorts and ranks; a person makes every decision.

- **Similar shots:** it groups near-identical frames of one moment and suggests the keeper.
- **Low-value photos:** it flags screenshots, receipts, parking spots and accidental shots for
  review a page at a time.

**What it never does:** delete or edit a photo, or send photos off the device. Photos marked for
deletion go into one album, which you delete yourself in Photos, where Recently Deleted keeps them
for 30 days. Ranking and judging run on-device with Apple Vision and Apple's on-device model.

It's also a learning project: a first Swift and SwiftUI app, built through agent-driven
development.

## Status

Early. The app builds and shows an About screen; nothing reads the library yet. Also set up: the
agent workflow ([`AGENTS.md`](AGENTS.md) and the guardrails in [`.claude/`](.claude/)), the
Swift package for the app's logic, and CI.

- [`docs/design.md`](docs/design.md): the product and architecture, as first drafted.
- [`docs/spike-findings.md`](docs/spike-findings.md): what a feasibility spike measured.
- [`.claude/plans/`](.claude/plans/): one plan per feature in flight, broken into PRs.

## Setup

You need macOS 27, Xcode 27.2 and a free Apple account, plus `brew install just shellcheck`.

1. **A signing certificate**, so the Photos permission survives a rebuild. Signing in to Xcode
   doesn't create one: in Xcode › Settings › Accounts, pick your team, then Manage Certificates
   › + › Apple Development. If `security find-identity -v -p codesigning` lists it as invalid,
   import Apple's [WWDR G3 intermediate](https://www.apple.com/certificateauthority/) into the
   login keychain.
2. **`Config/Local.xcconfig`**: copy [`Config/Local.xcconfig.example`](Config/Local.xcconfig.example)
   and fill in your team ID. It's gitignored, so the team ID never reaches the repo. Without it
   the app still builds, signed ad hoc, but asks for the Photos permission again after every
   rebuild.
3. **UI tests** need macOS's Automation Mode, which asks for an admin password when they run.
   CI runs them on every PR, so locally you need them only when you're working on the UI.

## Running it

Open `PhotoCleanup.xcodeproj`. It has two schemes:

- **PhotoCleanup** runs the app with `--demo`, on generated photos. ⌘R, `just build` and
  Xcode's tools all use it, so the default never touches your library.
- **PhotoCleanup (Real library)** runs it on your Photos library. The first launch asks for the
  Photos permission, which belongs to this app, not to Xcode or a terminal.

## Development

- `just test` runs every test but the UI tests, which it only builds;
- `just test-ui` runs the UI tests on `--demo`;
- `just build` builds the app;
- `just lint` checks formatting and the hook scripts, and `just fmt` fixes the formatting.

CI runs the same `just lint`, `just test` and `just test-ui`.

## License

MIT
