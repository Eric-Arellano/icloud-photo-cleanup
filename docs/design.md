# Design (founding draft)

> **What this is.** The design as it stood when the repo was created (2026-11-29), taken from the
> plan-mode session that produced it. The per-feature plans in [`.claude/plans/`](../.claude/plans/)
> break it into PRs and are deleted as they land; this file keeps the overall picture they share,
> so that context isn't lost with them. The measurements behind it are in
> [`spike-findings.md`](spike-findings.md).
>
> **How to read it.** Where the code, a plan, or a later decision disagrees with this file, they
> win and this file is the bug. A backticked name like `mobile-review.md` is a plan in
> `.claude/plans/` (or was, once it has landed). "You" is the person reviewing their library.
>
> **Where it's headed.** This is a draft to be replaced, not maintained forever. As each plan
> lands, move what it enacts to where it belongs (the README for what someone runs, `AGENTS.md`
> for rules, a comment on the file that enacts a decision) and delete it here. What's left
> should become a short, future-facing product and architecture doc.

## Context

The iCloud Photos library has a large historical backlog, and two kinds of clutter are what make it
overwhelming:

1. **Similar shots.** Several near-identical frames of one moment, where only the best one (or two)
   is worth keeping. Photos hides some of these from view ("similar photos" in the Library tab) but
   never asks you to pick a keeper. Its Duplicates album catches only identical files.
2. **Low-value photos.** Screenshots that did their job, receipts, parking spots, whiteboards,
   pocket shots. None of these is sentimental, and they bury the photos that are.

The goal is a native Mac app that does the tedious part, sorting and ranking, while leaving every
deletion to a human. It's a one-time cleanup of the backlog, plus a monthly incremental run for new
photos, mainly for the similar-shots step. The Mac comes first. The design stays ready for an
iPhone/iPad version for review sessions on flights and the subway (`mobile-review.md`).

The library is about 15.7k photos spread over 20 years, far too many to review in one sitting.
**The tool has to work in short bursts of focus.** That means:
- making real progress on a handful of photos, then stopping;
- never being pushed to decide photos you haven't looked at just to finish a batch;
- preparing only the stretch of the library you're about to review;
- knowing where you left off, whether you're working forward from the oldest photos or backward
  from the newest.

It's also a learning project: a first native Apple-platform app, built entirely through
agent-driven development, in Swift and SwiftUI (familiar ground is SvelteKit/TS).

**Out of scope for v1:** videos (a later plan), deleting anything from code, distributing the app
(it runs only on your own devices), sharing it with other people.

## Decisions so far

- **Swift, PhotoKit, one native app** (2026-11-28). Reading Photos' database file directly needs
  Full Disk Access for the editor or terminal, which was ruled out. PhotoKit needs only a Photos
  permission scoped to one signed app, and once the app is Swift, a second stack adds nothing.
- **Mac first, phone-ready** (2026-11-29). iPhone and iPad come in `mobile-review.md`. Until then
  the design keeps four things portable:
  - no AppKit in the shared package;
  - review state keyed by cloud identifiers;
  - an append-only, mergeable decision log;
  - the irreplaceable data in its own small store.
- **Paid Apple Developer Program: decide when `mobile-review.md` starts** (2026-11-29). The Mac app
  needs nothing paid.
- **On-device AI first; Claude only if it earns it** (2026-11-29). Apple's on-device model judges
  close calls and ambiguous low-value photos: free, offline, and the photos never leave the device.
  Claude becomes an opt-in second opinion (`claude-second-opinion.md`) only if the tuning plan
  shows on-device agreement is clearly worse.
- **Protected means favorites only** (2026-11-29). Edits become ranking boosts, not protection.
- **SwiftData for storage** (2026-11-29, agent's call; reasons under Architecture). It falls back
  to GRDB behind the same `Store` API if it fights us in `library-inventory.md` PR 1.
- **macOS 27 / iOS 27 deployment target; CI on GitHub's `xcode-27` runner** (2026-11-29).
- **App Sandbox on** (2026-11-29).
- **VS Code stays the main workplace** (2026-11-29): the Claude Code extension plus the Swift
  extension, with Xcode open alongside to run, preview and debug.

The measurements these rest on are in [`spike-findings.md`](spike-findings.md).

## Product

### What it does

Two review queues, both fed by a pipeline that runs inside the app, plus a commit step:

- **Similar shots.** The app groups frames of the same moment into *scenes*, ranks them, and
  suggests a keeper. You confirm with one key or pick a different one.
- **Low-value photos.** The app flags candidates by category; the on-device model judges the
  ambiguous ones and flags anything that might be sentimental. You confirm a page of thumbnails at
  a time.
- **Commit.** Everything you marked for deletion goes into one Photos album, kept in sync with your
  decisions. You then delete it in Photos yourself (⌘A, ⌘⌫), and Recently Deleted keeps it for 30
  days.

By default nothing leaves your devices. The app has no network access of its own, and iCloud
downloads go through PhotoKit.

### Working in short sessions

The library is divided into **calendar months**. A month is the unit of preparation and of
progress; your decisions are the unit of work inside it.

- **Nothing is prepared until you need it.**
  - The only whole-library step is a metadata scan. It takes about a second, and is incremental
    after the first run (PhotoKit persistent change tokens).
  - When you open a month, the app prepares that month only: images, metrics, Vision, grouping,
    rule-based suggestions, then the on-device judge for that month's close-call scenes and
    low-value candidates.
    - The local steps take about 3 s for a median month and about 2 min for the largest.
    - The judge takes ~5 s per close call, in the background. Clear scenes are reviewable at once.
  - In the background it also prepares the **next month in your direction**, so the next session
    starts instantly.
- **There's no batch to finish.** Quitting is free. Anything you haven't decided stays undecided,
  which means it stays in your library.
  - The only bulk actions, quick confirm's "accept page" and low-value's "done with page", apply
    to the items on screen, and say how many they'll record before they record them.
- **Skip means "not now", and it sticks.** S marks an item *deferred*. That's stored, but it isn't
  a decision. Continue passes over deferred items, so a scene you skipped doesn't greet you every
  session. When only deferred items are left in a month, its page says so: "6 deferred: review
  them, or mark the month done".
- **You say when a month is done, and that's stored.** Every month has a review status that only
  you set:
  - **Not started**: never opened.
  - **In progress**: opened, or anything decided or deferred.
  - **Done**: you pressed "Mark month done". Undecided and deferred items then stay in the
    library untouched; the confirmation says how many ("14 undecided photos stay as they are").
    No decision is invented for them.

  When the last item in a month is decided, the app *offers* "Mark March 2019 done?". It never
  marks a month done itself. Done months are skipped by Continue and shown ✓ on the timeline.
  "Reopen" turns a done month back to in progress.
- **New photos don't reopen a done month.** If photos arrive later in a month you finished
  (a late iCloud sync, an import from an old phone), the month shows "✓ · 3 new". Its queues then
  show only those new items. Deciding them, or marking it done again, clears the badge.
- **Where you left off.** The app remembers the last month you worked in, and a direction:
  *newer → older* (the default; recent photos are the easiest to judge, and new ones keep
  arriving) or *older → newer*.
  - **Continue** resumes at the first undecided, non-deferred item in the last month. If there's
    none, it goes to the next month in your direction that isn't done.
  - The direction can be flipped at any time.
  - You can jump to any month from the timeline. Continue picks up from whichever month you were
    last in.
- **Commit is independent of progress.** It takes whatever is marked delete, from any months,
  whenever you like. It never waits on a month being done.

### Who decides what

| Step | Done by | Why |
| --- | --- | --- |
| Read the library | deterministic (PhotoKit, read-only) | Facts; repeatable |
| Protect photos | deterministic rule: favorites | Your clearest past choice, and auditable |
| Group similar shots | local ML + rules (time window, Vision feature prints, burst IDs) | Repeatable, free, private |
| Rank frames in a scene | deterministic (sharpness, exposure, Vision aesthetics and face capture quality, burst pick, edit and album boosts) | Free, and usually right on technical quality |
| Break close calls | **on-device model** (Claude only if `claude-second-opinion.md` lands) | Taste: expression, the moment, composition. It can also say "keep two", and why |
| Find low-value candidates | local (screenshot subtype, Vision labels, `isUtility`, dark/blur heuristics) | Cheap, high-recall net |
| Judge low-value candidates | **on-device model**, with Vision-recognized text | Context: a meme vs. a screenshot of a text from Mom |
| Decide | **you** | Every photo that leaves has a human decision on record |
| Delete | **you, in Photos** | The app only adds to and removes from an album; Photos does the delete and keeps Recently Deleted as undo |

How your past choices count:
- **Protected** (never suggested for deletion by any queue, shown with a lock, still eligible as a
  scene's keeper): **favorites** (decided 2026-11-29).
- **Keep signals** (a UI badge plus a ranking boost, but not protection):
  - edited by you in Photos, on iPhone or Mac, or in a non-Apple editor: a strong boost;
  - in one of your albums, with its name shown;
  - an iPhoto-era legacy edit: a mild boost.

  Camera processing counts for nothing. If the adjustment info can't be read, there's no boost.
- **Hidden photos are skipped entirely.** They're never shown, never judged, never suggested.
  There are none today.
- **Sentimental hint** (excluded from the low-value queue only): photos where Vision finds a human
  face. A blurry frame of Grandma in a scene can still lose to a sharp one; she just never shows
  up as "low value".

### UX

A native macOS app window, dark (photos read best on dark), keyboard-first. Touch versions of these
screens come with `mobile-review.md`.

**Timeline (home)** is one row per year with twelve month cells. Each cell shows your review
status as its main mark; preparation state and counts sit underneath.
```
┌ Photo cleanup ─────────────────────── [Continue ⏎]  direction: newer → older ⇅ ────────┐
│        J   F   M   A   M   J   J   A   S   O   N   D                                   │
│ 2026   ·   ·   ·   ·   ·   ·   ·   ·   ✓   ✓   ✓   ◐   ← last here: Dec 2026, 14 left  │
│ 2025   ·   ·   ·   ·   ·   ·   ·   ·   ·   ✓3  ·   ·     ✓3 = done, 3 new photos since │
│ 2024   ·   ·   ·   ◐   ·   ·   ·   ·   ·   ·   ·   ·     Apr 2024: 6 deferred          │
│ …                                                                                      │
│ · not started   ◐ in progress   ✓ done (by you)     small ▓ = prepared, ready to review │
├────────────────────────────────────────────────────────────────────────────────────────┤
│ Marked for deletion, not yet in the album: 212 photos (1.1 GB)           [Commit…]     │
└────────────────────────────────────────────────────────────────────────────────────────┘
```
Hovering a month shows its counts (scenes and low-value: decided / deferred / undecided). Clicking
a month opens it.

**Every review screen has a compact month strip** across the top: the current year's twelve months
with the same marks, ‹ › to move between years, and the current month highlighted. You can switch
months without going home. The month's header carries its counts and the **Mark month done**
button. An unprepared month opens with a progress bar for the local steps. Clear scenes are
reviewable while the judge works on the close calls. Inside a month, similar shots come first,
then low-value.

**Similar shots: focus view** shows one scene per screen. Close calls and anything the judge
picked land here.
```
┌ Similar shots · Mar 2019 · 13 / 41 ─────────────── [Quick confirm] [Focus] ? ┐
│ Suggested keeper: C — judge: "both kids looking at camera; B is sharper but  │
│ one has eyes closed"                        rules: sharpest = B, Vision = C  │
│                                                                              │
│                        ┌──────────────────────────┐                          │
│                        │   hero: focused frame    │                          │
│                        └──────────────────────────┘                          │
│        [A ✕]  [B ✕]  [C ★]  [D ✕]  [E 🔒]     ← filmstrip                    │
│        focused C: sharpness ▇▇▇▆  face quality 0.61  aesthetics 0.52  12 MP  │
├──────────────────────────────────────────────────────────────────────────────┤
│ ⏎ accept · 1–9 keep only that · K also keep · A not similar (keep all)      │
│ X reject focused · ←/→ focus · C compare 2-up · Z 100% · U undo · S defer   │
└──────────────────────────────────────────────────────────────────────────────┘
```
- ⏎ records keep for the suggested keepers and delete for the rest, then moves on. The next two
  scenes' hero images are already downloading (78 % of 2048 px images come from iCloud).
- **A (not similar)** keeps everything and records that the grouping was wrong. That becomes a
  label for tuning the grouping threshold later.
- **C compare** shows the focused frame next to the suggested keeper with zoom and pan synced, for
  checking focus and eyes.
- **U undo** reverts the last decision batch, from anywhere.
- Protected frames can never be marked ✕; pressing X on one shows why it's protected.

**Similar shots: quick confirm** is for scenes whose tier is *clear* (a protected or
burst-selected keeper, or a decisive score margin). It shows twelve scenes per page, one row each,
with the keeper ringed. Click a frame to change the keeper, or press S on a row to defer it.
⏎ accepts the rest of the page; its label gives the count ("Accept 11 scenes: keep 11,
delete 23"). This is where most of a month goes quickly.

**Low-value** has category tabs: Screenshots · Documents & receipts · Accidental (dark, blurry,
pocket) · Utility (parking, signs, products) · Saved images & memes · Unsure.
```
┌ Low-value · Screenshots (812) ───────────────────────────── page 3 / 34 ┐
│ ⚠ might matter (2):  [img ⚠]  [img ⚠]          ← shown first, not marked│
│ [img ✕] [img ✕] [img ✕] [img ✕] [img ✕] [img ✕] [img ✕] [img ✕]        │
│ [img ✕] [img ✕] [img  ] [img ✕] …   hover: the judge's reason           │
├─────────────────────────────────────────────────────────────────────────┤
│ click/space toggle · shift-click range · ⏎ lightbox · D done with page  │
└─────────────────────────────────────────────────────────────────────────┘
```
Tiles start marked ✕ unless the judge flagged a sentimental risk or said "unsure". **D (done with
page)** records a decision for every tile on the page, delete or keep, so nothing is decided by
omission.

**Commit sheet** shows how many photos are marked (by queue), the estimated space, and a sample
grid. It's a dry run until you press **Update album**. The album is *synced*: newly marked photos
are added, and photos you've since changed to keep are removed. Below that are the Photos
instructions. The key warning: in an album, ⌫ only *removes from the album*, so use **⌘⌫** to
delete from the library. After you delete, the next scan reconciles, and those items show as
deleted.

## Architecture and stack

### Decisions

- **One native app, one language.** A SwiftUI app in Swift 6 (language mode 6, strict
  concurrency), macOS 27 first.
  - **The package:** all logic lives in a local Swift package, `PhotoCleanupKit`: the store,
    protection and keep signals, grouping, ranking, review state, the judge, and the commit
    planner. It contains no AppKit, so it carries over to iOS unchanged.
  - **The app target** holds only the views, the `@main` app, and the live adapters that need the
    Photos permission at runtime.
  - **The fast loop** is `swift test` on the package.
  - **No CLI touches the real library.** A binary run from a terminal gets the terminal's Photos
    permission, not the app's.
- **Project setup.** An Xcode project (`PhotoCleanup.xcodeproj`) with a macOS app target, a
  UI-test target and the local package.
  - Folders are *synchronized groups*, so adding a file never touches `project.pbxproj`.
  - Build settings live in text `.xcconfig` files under `Config/`.
  - Signing: automatic, Personal Team. `DEVELOPMENT_TEAM` lives in a gitignored
    `Config/Local.xcconfig` (an `.example` is committed), so the public repo carries no team ID.
    CI builds with `CODE_SIGNING_ALLOWED=NO`.
  - The bundle ID is reverse-DNS with no personal name, and never changes, because the Photos
    permission is keyed to it plus the certificate.

  *Rejected: a SwiftPM-only build with a bundling script (the spike's approach), because Xcode's
  MCP tools, previews, automatic signing and the iOS target all assume a project. Also rejected:
  XcodeGen/Tuist, to revisit only if pbxproj churn becomes a problem.*
- **App Sandbox on, with no network entitlement by default.** The only entitlement is the Photos
  library. iCloud downloads go through PhotoKit's system service. *To verify in foundation PR 1:*
  that hero downloads work without `com.apple.security.network.client`. The entitlement arrives
  only with `claude-second-opinion.md`, if ever.
- **Identity: cloud identifiers.** Every table that records your choices (decisions, deferrals,
  "not similar" labels) keys photos by `PHCloudIdentifier.stringValue`, mapped in bulk at scan time
  (~1.7 s for the library). The device-local `localIdentifier` is only a cache column. Scene IDs
  are content-derived, a hash of the sorted member cloud IDs plus the algorithm version, so the
  same scene gets the same ID on any device.
- **Storage: SwiftData, in two stores.**
  - The **Decisions store** is small and irreplaceable: decision batches and decisions, deferrals,
    month reviews, cursor, settings, "not similar" labels. Its models follow CloudKit's modeling
    rules from day one (defaulted or optional properties, no unique constraints, optional
    relationships), so `mobile-review.md` can sync it either way. Decisions are append-only
    records with a UUID, the device and a timestamp. Undo appends an "undo batch" rather than
    deleting.
  - The **Library cache store** is rebuildable from PhotoKit plus recomputation: assets, metrics,
    Vision results, scenes, suggestions, jobs and prepare steps. Unique constraints are fine here.
  - Access goes through a narrow `Store` API in the package. Background writers (`prepare`) are
    `@ModelActor`s, and views read through `@Query` or the store's observable models.
  - Schema: a `VersionedSchema` plus `SchemaMigrationPlan` from v1. Both store files are copied
    aside before every migration and every album update.
  - Tests use in-memory `ModelConfiguration`s.

  *Why SwiftData over GRDB (the agent's call):*
  - it's Apple's framework, so there's no dependency;
  - it's the "native way" you'd want to learn;
  - it has a built-in path to CloudKit sync if you go paid;
  - the scale is small (~16k photos), so its weak spots (no GROUP BY, so aggregate in memory or
    with `fetchCount`; no `Sendable` models, so use `@ModelActor`) don't bite.

  *Its risk for agent-driven work:* mistakes surface as runtime crashes rather than SQL errors. The
  in-memory tests and the narrow `Store` API keep that contained. *Fallback:* if SwiftData fights
  us in `library-inventory.md` PR 1, swap to GRDB behind the same API before anything else depends
  on it.
- **Work is prepared one month at a time, on demand.**
  - `prepare(month)` is one idempotent async function. Its steps, in order: images and metrics →
    Vision → group → rule suggestions → judge.
  - Each step records its own completion and version, so a crash or an upgraded algorithm resumes
    or redoes only what's stale.
  - A `PrepareQueue` actor consumes the `jobs` table. Jobs survive a restart, and the UI observes
    progress.
  - Months are cut in local time. A scene belongs to the month of its first photo.

  *Rejected: running the pipeline over the whole library up front, because it costs time and
  battery on months you may not reach for weeks. Also rejected: a fixed-size batch of N photos as
  the unit, because "where did I leave off" has no natural answer for it, and a month does.*
- **Grouping works on time-gap sessions, so month-by-month equals all-at-once.** A session is a
  run of photos with no gap longer than the grouping window. `prepare(month)` takes every session
  that *starts* in the month, even one that runs past midnight on the 31st. A test asserts that
  grouping month by month gives exactly the scenes that grouping the whole demo library at once
  does.
- **A month's review status is a human signal, stored. Its counts are derived.** Four kinds of
  local state, each with one owner:
  - `MonthReview(month, status: inProgress | done, doneAt, reopenedAt)` is set only by your
    explicit actions. Opening a month creates the `inProgress` record; marking it done or
    reopening updates it.
  - `Deferral(item, deferredAt)`: S writes one, and a decision clears it. A deferral isn't a
    decision.
  - Counts (decided / deferred / undecided, and photos new since `doneAt`) are computed from
    decisions and assets at read time, so they can't drift.
  - `ReviewCursor` holds the last month and item, plus the direction.

  "New since done" means `firstSeenAt > doneAt`. `scan` stamps `firstSeenAt`, so a late sync never
  reopens a month or makes you review it again.
  *Rejected: inferring "done" from every item being decided, because then deferred items keep a
  month open forever and Continue keeps bringing you back to it.*
- **The library boundary is a protocol.** `PhotoLibrarySource` (fetch assets, adjustment info,
  album membership, cloud IDs, change tokens, images) has two implementations:
  - `PhotoKitLibrary`, in the app target: it always fetches with `includeAllBurstAssets`, excludes
    hidden and shared-album assets, and goes incremental through `PHPersistentChangeToken`.
  - `DemoLibrary`, in the package: seeded, Core Graphics-generated scenes with fake metadata. It
    backs previews, UI tests, CI and every agent's manual check (`--demo`). In demo mode the app
    never constructs `PhotoKitLibrary`, so it never asks for the Photos permission.
- **Images come from PhotoKit, not a disk cache.**
  - Grids use `PHCachingImageManager` (512 px, always local).
  - Hero and compare use 2048 px with network access allowed, a progress indicator, and prefetch
    of the next two scenes.
  - Metrics, Vision and the judge read 512–1024 px.

  A disk cache appears only as `mobile-review.md`'s offline pack.
- **Local ML is Apple Vision's Swift API:**
  - `GenerateImageFeaturePrintRequest` (native `distance(to:)`);
  - `CalculateImageAestheticsScoresRequest` (`overallScore`, `isUtility`);
  - `DetectFaceCaptureQualityRequest` (face presence and quality: the sentimental hint and the
    eyes-closed proxy);
  - `ClassifyImageRequest` (labels);
  - `RecognizeTextRequest` (text in screenshots and documents, for the judge).

  Vision needs no permission, so its tests run in `swift test`. Image metrics are first-party:
  Laplacian variance (Accelerate/vImage) for sharpness, a luminance histogram for exposure, dHash.
  *Later, if needed:* `DetectFaceLandmarksRequest` eye openness, if face quality misses blinks.
- **The judge is a protocol; the default is on-device.** `Judge` has one implementation at first,
  `AppleOnDeviceJudge`, built on FoundationModels' `SystemLanguageModel`.
  - Guided generation with a `DynamicGenerationSchema` whose `anyOf` lists exactly the frames in
    the request, so the reply can't name a photo that isn't there.
  - Up to 12 frames per request at 512–1024 px, plus each frame's deterministic signals as text.
  - Frame order is shuffled, and a close call is asked twice with different orders. Disagreement
    means "no suggestion" (the spike saw a possible position bias).
  - Model unavailable (Apple Intelligence off, model not downloaded), a guardrail refusal or a
    context overflow → no suggestion, and the UI says why.
  - Results are cached by (prompt version, OS build, image hashes), so a re-run is free.

  Possible later judges behind the same protocol: Claude (`claude-second-opinion.md`) and Apple's
  Private Cloud Compute model (needs the paid program plus an entitlement).
- **Write-back is album-only, and synced.** It uses `PHAssetCollectionChangeRequest` on an album
  named "Photo cleanup · to delete".
  - Right before writing, commit re-fetches each asset and re-applies protection (you may have
    favorited one since the scan).
  - The sheet is a dry run until you confirm.
  - After writing, it reads the album back and records per-asset outcomes (added, removed,
    skipped-protected, missing).

  *Considered, not done: deleting through `PHAssetChangeRequest.deleteAssets`, because an album
  keeps the destructive step inside Photos where you can see it. Rejected: an exact-duplicates
  queue, because Photos' Duplicates album already merges those.*
- **UI architecture.** SwiftUI with `@Observable` models (per Apple's `swiftui-specialist` skill),
  and AppKit only where SwiftUI falls short (likely the synced zoom and pan in compare). Keyboard
  handling is a pure Swift reducer `(state, key) → (state, effects)` in the package, tested with
  Swift Testing; iPad keyboards reuse it later. Views stay thin and get `#Preview`s fed by the
  demo library.
- **Tooling:**
  - Swift Testing for the package; XCUITest for flows on `--demo`.
  - `swift format` (bundled), configured by `.swift-format`.
  - A root `Justfile`: `just test` runs `swift test` + `xcodebuild test`, `just lint` runs
    `swift format lint --strict`, `just build`, `just run-demo`.
- **CI is GitHub Actions on `runs-on: xcode-27`** with Xcode 27.2 selected explicitly. It runs
  `just lint`, `swift test`, and `xcodebuild build test` unsigned on the demo library. Tests that
  need the on-device model skip when it's unavailable.

### How you and the agents work

**Where you work:**
- **VS Code is home.** The Claude Code extension, plans, diffs, git and PRs stay as they are. Add
  the official Swift extension (swiftlang), which gives live diagnostics for the package. The
  agents can read them, too.
- **Xcode stays open alongside.** Use it to run the app (⌘R), look at the previews canvas, debug
  (Debug View Hierarchy, LLDB), profile (Instruments), and edit signing and capabilities. Its MCP
  tools only work while it's open.
- **Its built-in Claude Agent** is handy for in-context "explain this" questions while learning.

**The loop an agent follows for a change, cheapest check first:**
1. **Logic** in `PhotoCleanupKit`: write the Swift Testing tests, then run `swift test`, which takes
   seconds. Most PRs live here.
2. **Build** with Xcode's MCP `BuildProject` (structured errors) or `xcodebuild build`.
3. **Views:** render the affected `#Preview`s to PNG with MCP `RenderPreview` and look at them, for
   example for clipped text, which the render doesn't flag.
4. **Flows:** run XCUITest against `--demo`. For a one-off check, launch the demo app and take a
   window screenshot (`screencapture -l<window id>`).
5. **Real library:** only when you ask. The app is launched with `open`, so the permission and data
   stay with the app.

Apple's skills come from the `xcode-integration` plugin, which Xcode refreshes with each release,
so they aren't vendored. How the VS Code extension loads them (a local plugin marketplace, or an
export into a gitignored skills folder) is foundation PR 1's first task. The sibling skills
(plan-adopt, plan-advance, test-rigor, prune-comments) are vendored as before.

### Layout (target)

```
AGENTS.md  CLAUDE.md (@AGENTS.md)  README.md  LICENSE  Justfile  .swift-format  .mcp.json (xcode)
PhotoCleanup.xcodeproj          macOS app + UI-test targets (iOS target added by mobile-review)
App/                            @main app, Views/, PhotoKitLibrary, PhotoKitAlbumWriter, entitlements
AppUITests/                     XCUITest, always launched with --demo
Config/                         Base.xcconfig, App.xcconfig, Local.xcconfig.example (DEVELOPMENT_TEAM)
Packages/PhotoCleanupKit/       Package.swift; Sources/PhotoCleanupKit/{Store, Library, Analysis,
                                Scenes, LowValue, Judge(prompts/*.md), Review, Commit, Demo};
                                Tests/PhotoCleanupKitTests (mirrors Sources; Fixtures/ with README)
.claude/                        settings.json  hooks/{format-file.sh, photos-guard.sh}
                                rules/swift.md  skills/{plan-adopt, plan-advance, test-rigor,
                                prune-comments}  plans/
.github/                        workflows/ci.yml  dependabot.yml (swift, github-actions; grouped)
```

### Guardrails (AGENTS.md hard rules, enforced where possible)

This app reads a private photo library and can add to and remove from its albums, and the repo is
public. Each rule guards one of those facts.

- **Nothing deletes or edits a photo.** PhotoKit *can* delete, so this is enforced in code.
  - The only `PHPhotoLibrary.performChanges` call lives in `PhotoKitAlbumWriter`, and it uses only
    `PHAssetCollectionChangeRequest` (create the album, add assets, remove assets).
  - A package test scans the sources and fails on `deleteAssets`, `deleteAssetCollections`,
    `PHAssetChangeRequest`, `PHContentEditingOutput`, `creationRequestForAsset`, and any
    `performChanges` outside the writer.
  - A seeded property-style test (parameterized Swift Testing over generated libraries) asserts
    that no protected or undecided asset ever reaches the `AlbumWriter`.
  - `.claude/hooks/photos-guard.sh` (PreToolUse, Bash) **denies** `osascript` that mentions Photos
    and `tccutil`, and **asks** before launching the built app without `--demo`.
- **Suggestions never become decisions.** No code path turns a suggestion into a decision.
  Decisions are written only by the review layer in response to your input.
- **Photos stay on your devices.** No code sends image data or library metadata off the device.
  The app has no network entitlement. Adding one, or any other path off the device, is a decision
  for you, made in a plan.
- **No test reaches the network or the real library.**
  - Package tests run under a trait that installs a `URLProtocol` failing every request.
  - `PhotoKitLibrary` lives in the app target, so package tests can't construct it.
  - UI tests always pass `--demo`.
  - Each guard has its own test.
- **No library data in the repo.** That means no images, thumbnails, identifiers, names, places or
  labels from the real library in code, fixtures, tests, commits or PR text. Aggregate counts are
  fine. Agents work on the demo library, and open the app's container or launch the app on the real
  library only when asked. `settings.json` denies `Read` under `~/Pictures/**` and the app's
  container.
- **Ask before adding a dependency.** Prefer Apple's frameworks, then simple first-party code. This
  plan currently needs none.
- **Follow Apple's skills for SwiftUI and tests.** Use `swiftui-specialist` and
  `swiftui-whats-new-27` when writing views, and `modernize-tests` for tests, via the
  `xcode-integration` plugin. Swift 6 language mode; no new `ObservableObject`.

**Verifying a change** is `just lint && just test`, plus rendered previews and the UI test for UI
changes. Everything else is copied from the siblings' AGENTS.md: comments, docs, testing
philosophy, PR sizing, and Off limits.

## Roadmap

1. **Feasibility spike.** Done 2026-11-28/29; see [`spike-findings.md`](spike-findings.md).
2. **Create the repo** with these docs and the plans. Done 2026-11-29.
3. **`repo-foundation.md`**, starting with PR 1.

Plans depend on each other in a chain:
- foundation → inventory → similar shots → review & commit. That's **milestone 1**: usable for
  similar shots on the Mac, with rules only.
- Then on-device judging → low-value → tuning (which includes the monthly run).
- Then `mobile-review.md`.
- `claude-second-opinion.md` lands only if tuning says so.

Each plan's Context names what it lands after.

### Milestones

Each is checked by hand, in short real sessions on the real library.

- **Milestone 1 (after review-and-commit):**
  - Launch the app on the real library, let it scan, and Continue into the current month. Check
    the contact sheet for that month.
  - Decide a few scenes in the focus view and a page of quick confirm, deferring some. Quit.
  - Relaunch. Continue should land on the first undecided, non-deferred item. Check that the
    deferred scenes are still undecided, and that the next month was prepared in the background.
  - Mark the month done, with deferred items left. Check that the timeline shows ✓, Continue moves
    on and never returns to it, and Reopen brings it back.
  - Flip the direction once and confirm Continue follows it.
  - Open Commit as a dry run, then update the album while months are still in progress. Change one
    decision to keep and update again; check it left the album.
  - In Photos, check that the album holds exactly the rejected frames and no favorites. ⌘⌫ them,
    rescan, and check that the timeline shows them as deleted.
- **Milestone 2 (on-device judging):** open a fresh month. Clear scenes should be reviewable at
  once and close calls should gain the judge's pick within seconds. Turn Wi-Fi off and check that
  judging still works.
- **Milestone 3 (low-value):** the same flow on one month's screenshots and one other category.
- **Milestone 4 (mobile):** decide part of a month on the Mac, continue it offline on the iPhone
  (airplane mode), reconnect, and check that both devices agree on every decision.
