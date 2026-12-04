# Agent guide

How we want code written here, and the rules this project can't afford to have broken.

**The code is the source of truth.** Commands are defined in the [`Justfile`](Justfile), and the
layout is the filesystem. The README orients someone getting started and can lag behind: when it
disagrees with the code, the code wins and the README is a bug to fix.

What isn't built yet is described in [`docs/design.md`](docs/design.md), the founding draft, and
[`docs/spike-findings.md`](docs/spike-findings.md), the measurements it rests on. Read the
sections a plan points to before starting its PR.

## Hard rules

This app reads a private photo library and can change its albums, and the repo is public. Each
rule below guards one of those facts, and says what enforces it.

- **Nothing deletes or edits a photo.** The app's only write to the library is adding photos to
  one album and removing them, through `PHAssetCollectionChangeRequest`; a human deletes them
  in Photos. `photos-guard.sh` denies scripting Photos, and the source scan in
  [`SourceScanTests.swift`](Packages/PhotoCleanupKit/Tests/PhotoCleanupKitTests/SourceScanTests.swift)
  fails on any other PhotoKit change.
- **Suggestions never become decisions.** Grouping, rules and the judge may suggest; only the
  review layer writes a decision, and only in response to a human's input. Not enforced yet.
- **Nothing leaves the device.** No code sends image data or library metadata off the device, and
  the app has no network entitlement. Adding one, or any other path off the device, is the
  author's decision, made in a plan. The source scan bans networking APIs in the package; the
  app is not enforced yet.
- **Reach the real library only through the app, and only when asked.** Work on the demo library
  (`--demo`). Don't read `~/Pictures` or the app's container, query a library's database, script
  Photos, or change the Photos permission. A binary run from a terminal gets the terminal's Photos
  permission, not the app's, so no CLI touches the real library either. Enforced by
  [`.claude/settings.json`](.claude/settings.json), which denies `Read` on those paths, and
  [`.claude/hooks/photos-guard.sh`](.claude/hooks/photos-guard.sh), which denies or asks before the
  Bash equivalents and before launching the app without `--demo`.
- **No test reaches the network or the real library.** Tests run on generated data, and UI tests
  always launch with `--demo`. Package tests run under the `.noNetwork` trait, which the source
  scan requires on every suite; the rest is not enforced yet.
- **No library data in the repo:** no images, thumbnails, identifiers, names, places or labels
  from the real library, in code, fixtures, commits or PR text. Aggregate counts are fine.
  Enforced only by reading the diff (§ Verifying a change).
- **Ask before adding a dependency**, including a Swift package, a GitHub Action or a Homebrew
  tool. Prefer Apple's frameworks, then first-party code when it is simple to write, because
  supply-chain security is a pain. The settings ask before `brew install` and
  `swift package add-dependency`.
- **No secrets, team ID or absolute home paths** in code, config or fixtures. `DEVELOPMENT_TEAM`
  lives only in `Config/Local.xcconfig`, which [`.gitignore`](.gitignore) keeps out.

## Verifying a change

Run `just lint && just test` before saying a change works, however narrow the change. CI runs the
same recipes, plus `just test-ui`.

`just test` builds the UI tests but doesn't run them. Running them turns on macOS's Automation
Mode, which asks the human for an admin password, so run `just test-ui` locally only when the
human asks; otherwise CI runs it. Never suggest turning off that password prompt.

A change that builds but has not been run is not verified. Report what you actually ran; if
something is failing or you skipped a step, say so. A test that fails and then passes unchanged
is a flake: name it in your report, but don't stop to fix it unless asked.

Before committing, read `git status` and the diff for library data, a team ID and absolute home
paths.

## Claude Code plans

`.claude/plans/` holds a plan per multi-step feature currently in flight: the design, the
decisions behind it, and the PRs it breaks into. Each is named for its feature, so `ls` the
directory before starting a change and read one only when its name covers what you were asked
to do. Each plan's Context names the plan it lands after.

A plan is where the work was headed, not a spec. Where the code has since moved on, the code
wins: say so rather than following the plan into a design it already abandoned.

Plans are deleted, not archived. `/plan-advance` folds each landed PR back into its plan, and
the PR that lands the last one removes the file, so a plan here is always unfinished work.
`/plan-adopt` brings a plan mode plan in from `~/.claude/plans`, using a name that will route
correctly. The cross-plan picture survives in `docs/design.md`.

Write a plan in the one shape `/plan-advance` edits by heading: `# Title`, `## Context`,
`## Decisions`, then a top-level `## PR N: <title>` for each PR in landing order, each able to land
alone, then `## Verification`. Anything else, such as steps for the human or follow-ups, gets its
own `##` section after the PRs. One feature per file: a plan that would hold several becomes
several plans.

## General development principles

Context beats dogma: sometimes DRY is right, sometimes WET. Beyond that, the defaults we want
differ from an agent's defaults:

- **Solve it the simplest way.** Future needs are hard to predict; simple code is the easiest
  to refactor, so no premature generalization.
- **Keep the abstraction level a reader can hold**, about seven things at once: helper
  functions, whitespace, data structures.
- **Value types and `let` by default.** A `struct` or `enum` unless identity is the point, and
  `map`/`filter`/`reduce` over a `for` loop that mutates when they read better.
- **Make illegal states unrepresentable** with enums and associated values:
  `case done(at: Date)`, not `status: String` beside an optional `doneAt`.
- **Composition over inheritance**: protocols and structs, not class hierarchies. A class is for
  shared mutable state with identity, such as an `@Observable` model.
- **`async`/`await` and actors** for concurrency, not completion handlers, `DispatchQueue` or
  locks.
- **Early `guard` returns**, so the main logic is not nested. **Extract pure functions** from
  impure ones; they are what tests reach easily.
- Don't bind a local that only renames something already named; inline the access instead. A
  local that names a computed value, or adds meaning, is fine. Tests get more slack for
  arrange-step locals.

### Where code goes

Code splits by what it may import:

- **`PhotoCleanupKit`**, the local Swift package in `Packages/PhotoCleanupKit`, holds all logic. It imports no AppKit or UIKit,
  so it carries over to iOS, and holds nothing that needs the Photos permission at runtime, so
  its tests can't reach the real library.
- **The app target**, in `App/`, holds the views, the `@main` app, and the live PhotoKit
  adapters. A view wires the package together; logic worth a unit test moves into the package.
- **UI tests**, in `AppUITests/`, launch the app only through `XCUIApplication.launchDemo()`.
- **Build settings** go in `Config/*.xcconfig`, never in `PhotoCleanup.xcodeproj`; the folders
  are synchronized, so adding a file leaves the project file alone.

### Comments

Prefer self-documenting code: a good name beats a comment explaining a bad one. What survives
that is worth a great deal, because it is what the code cannot say: a privacy invariant, a
subtle edge case, a quirk of PhotoKit or Vision. Write those, and give them the room they need.

The test is whether a reader could recover the fact from the code, the types, or the test name.
If not, write it. If so, the comment is a second copy of something that will drift.

- **Put it on the thing it explains**: the line, or the file header when it holds across the
  file. Not in a doc comment one level up.
- **Do not narrate the design of a function whose signature already shows it.** The shape to
  avoid is a summary line, a blank `///`, then a paragraph of rationale. Keep the summary; drop
  the paragraph.
- **Do not restate the test name above the test**, and skip prose that only reassures the
  reader.

### Docs

Our worry is not too few docs; it is docs that quietly stop being true.

- **A decision that one file enacts is documented on that file**, in a comment. Ask which file
  someone would have to edit to reverse the decision, and put the reasoning there.
- **The README covers what someone runs**, not how the build is wired.
- **Say it once, and briefly.** Never restate in prose what the code already states: no
  schemas, file trees or config values. Name the file that holds the fact instead.
- **Docs carry intent; code carries mechanism.** If a refactor that changes no behaviour would
  force you to edit a doc, that doc is describing mechanism. Fix the doc.
- **Record rejected alternatives as one-liners** (`*Rejected: X because Y.*`), but only when
  someone is likely to relitigate the decision. **Mark anything unresolved `**Open:**`** so it
  is greppable.
- **`docs/design.md` is a draft to shrink, not a spec to maintain.** When a PR enacts part of
  it, move that part to where it belongs (the README, this file, or a comment on the file that
  enacts it) and delete it from the doc in the same PR.

### Testing philosophy

- We deeply value tests to make it easier for us to maintain and extend the app. Whenever
  adding new functionality, you should generally add tests.
- Keep tests fast and independent. Put the logic worth testing in pure functions in the package,
  and test through the demo library, fakes behind the package's protocols, and in-memory stores.
- Don't re-test something that already carries its own guarantee: the standard library, an
  Apple framework, or a leaf module with its own exhaustive tests. Test the integration point
  instead: does *this* code call it correctly and handle the edges it exposes.
- **Fixtures are generated, never real.** Build them in the test or draw them from the seeded
  demo library. Nothing is copied from the real library, because it is private and the repo is
  public.
- **Prefer one `#expect(a == b)` on a whole `Equatable` value** over field-by-field checks: full
  equality catches an unexpected field a partial check would silently let through. Fall back to
  checking fields only when the full value is noisy or irrelevant to what the test is checking.
  Use `#require` where later lines depend on the value.
- Cover the edge cases the source code actually branches on: empty and boundary inputs, error
  paths, not just the happy path. A parameterized `@Test(arguments:)` covers a set of them
  better than copies of one test.
- **The top-level `@Suite` names the subject**: the type or function. **A nested suite names the
  situation**, so the path reads as a sentence. Never spell the suite into the test name; two
  levels is the working depth.

## PRs and sizing changes

- We squash-merge PRs, so a PR can have as many commits as needed; it is the atomic unit of
  change.
- Keep PRs as small and focused as feasible. Smaller PRs are easier to review, easier to
  understand later, and better for `git bisect`.
- Use "prefactor" PRs where you can: they refactor the code in anticipation of a feature without
  adding it yet.

## Off limits

Unless that is the task, do not touch:

- CI, in `.github/`;
- the guardrails in `.claude/settings.json` and `.claude/hooks/`;
- the app's entitlements and signing settings;
- the bundle ID, `dev.icloud-photo-cleanup.PhotoCleanup`. It must never change, because the Photos
  permission is keyed to it plus the signing certificate.
