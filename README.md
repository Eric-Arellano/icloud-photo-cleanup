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

Designed, not yet built. There's no app yet: what's set up so far is the agent workflow
([`AGENTS.md`](AGENTS.md) and the guardrails in [`.claude/`](.claude/)), an empty Swift package
for the app's logic, and CI.

- [`docs/design.md`](docs/design.md): the product and architecture, as first drafted.
- [`docs/spike-findings.md`](docs/spike-findings.md): what a feasibility spike measured.
- [`.claude/plans/`](.claude/plans/): one plan per feature in flight, broken into PRs.
  `repo-foundation.md` comes first.

## Requirements (planned)

macOS 27 with Xcode 27.2, and a free Apple Developer account. Setup instructions arrive with the
first app code.

## Development

Install [`just`](https://github.com/casey/just) and `shellcheck` with `brew install just
shellcheck`. Then:

- `just test` runs every test;
- `just lint` checks formatting and the hook scripts, and `just fmt` fixes the formatting.

CI runs the same `just lint` and `just test`.

## License

MIT
