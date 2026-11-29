# Review and commit

## Context

Lands after `similar-shots.md`, and completes **milestone 1**: the app is usable for similar shots
on the Mac, with rules only. It adds the review state, the screens for working through a month in
short sessions, and the one write the app ever makes to Photos: syncing an album of photos marked
for deletion. Design: [`docs/design.md`](../../docs/design.md) § Working in short sessions,
§ UX, and § Architecture and stack (review status, write-back, UI architecture, guardrails).

Facts from [`docs/spike-findings.md`](../../docs/spike-findings.md) this plan depends on:

- **Album write-back works, including bursts.** Creating an album and adding a normal photo and a
  non-key burst frame took 22 ms; both landed. Removing from an album works (11 ms), and the
  photo stays in the library.
- **2048 px is not local for 78 % of photos**, so the focus view must download with progress and
  prefetch the next scenes.
- **Cross-device identity works** through cloud identifiers, which the Decisions store keys on.

## Decisions

- **Suggestions never become decisions.** Decisions are written only by the review layer in
  response to input. No bulk action decides anything that isn't on screen, and each says how many
  it'll record first.
- **Decisions are append-only**, with a UUID, the device and a timestamp. Undo appends an undo
  batch rather than deleting.
- **A month's review status is a human signal, stored; its counts are derived.**
  `MonthReview` is set only by explicit actions, `Deferral` is not a decision, counts are computed
  at read time, and `ReviewCursor` holds the last month and item plus the direction (newer → older
  by default). "New since done" means `firstSeenAt > doneAt`.
  *Rejected: inferring "done" from every item being decided, because deferred items would keep a
  month open forever.*
- **Write-back is album-only, and synced**, to an album named "Photo cleanup · to delete". The
  person deletes in Photos with ⌘⌫, and Recently Deleted keeps it for 30 days.
  *Rejected: `PHAssetChangeRequest.deleteAssets`, because the album keeps the destructive step
  inside Photos where it's visible.*
- **Keyboard handling is a pure reducer** `(state, key) → (state, effects)` in the package, so
  it's testable and iPad keyboards reuse it later. Views stay thin.

## PR 1: Review state

- The Decisions-store models: `DecisionBatch`, `Decision`, `Deferral`, `MonthReview`,
  `ReviewCursor`, `NotSimilarLabel`.
- A `ReviewService` in the package:
  - months, each with its stored review status plus derived counts (decided, deferred, undecided,
    new since done) and prepare state;
  - `setMonthStatus(done | inProgress)`; marking done returns the undecided count it leaves
    untouched;
  - each month's queue (filtered by tier, and by decided / deferred / undecided / new since done)
    and scene detail (members, signals, suggestions);
  - `record(decisions)` (a batch, which must name every item it decides), `undo()` (appends an
    undo batch), and `defer` / `undefer`;
  - the cursor, and `continueTarget()`, which resolves the next item.
- Swift Testing tests against in-memory stores. `continueTarget` gets table-driven tests:
  - resuming mid-month;
  - passing over deferred items;
  - a month with only deferred items left (goes to the next month);
  - a done month (skipped);
  - both directions;
  - a done month with new photos (skipped by Continue; its queue shows only the new ones);
  - reopening.
- A separate test checks that marking a month done writes no decisions.

## PR 2: Similar shots focus view

- The keyboard reducer, pure and tested: ⏎ accept, 1–9 keep only that, K also keep, A not
  similar, X reject focused, ←/→ focus, C compare, Z 100 %, U undo, S defer, `?` help.
- The filmstrip, the signals strip, the reason line, hero prefetch of the next two scenes,
  compare 2-up with synced zoom and pan (likely the one AppKit piece), and the `?` overlay.
- Protected frames can never be marked ✕; X on one says why it's protected.
- Previews for each state. UI tests: accept with ⏎, override with 2, A for not similar, U to undo;
  each checks the decisions through `ReviewService`.

## PR 3: Timeline, month strip, Continue, and preparing on demand

- The timeline home screen, the compact month strip on every review screen, the month header
  (counts, Mark month done / Reopen, the "mark done?" offer once nothing is undecided), and
  ⏎ Continue with the direction toggle.
- Opening an unprepared month enqueues it on the `PrepareQueue`, with the next month in the
  current direction behind it. Progress shows in the month header; clear scenes are reviewable
  before the rest finish.
- UI tests on the demo library:
  - open an unprepared month, see it prepare, decide 3 of 10 scenes, defer 1, relaunch, and
    Continue lands on scene 5;
  - mark the month done; Continue moves to the next month and the timeline shows ✓;
  - flip the direction and Continue moves the other way;
  - switch months from the strip.

## PR 4: Quick confirm

- The clear-tier grid, twelve scenes per page with the keeper ringed. Clicking a frame changes
  the keeper; S leaves a row undecided. Accept-page states its counts ("Accept 11 scenes: keep 11,
  delete 23") before it records them.
- A UI test checks that deferred rows stay undecided.

## PR 5: Commit to Photos

- The `AlbumWriter` protocol, `PhotoKitAlbumWriter` in the app target (the only
  `performChanges` call, using only `PHAssetCollectionChangeRequest`), and a fake.
- Commit:
  - backs up both stores;
  - re-fetches assets and re-applies protection (a photo may have been favorited since the scan);
  - is a dry-run sheet until confirmed;
  - syncs the album (adds new deletes, removes changed-to-keep), reads it back, and records
    `CommitBatch` / `CommitItem` with a status for each asset (added, removed,
    skipped-protected, missing);
  - is idempotent.
- The property-style guardrail test: parameterized Swift Testing over generated libraries
  asserts that no protected or undecided asset ever reaches the `AlbumWriter`.
- The ⌘⌫ instructions in the sheet: in an album, ⌫ only removes from the album.
- Reconciliation after a rescan shows deleted assets as deleted.
- Bursts need no special handling: non-key frames add, show and remove like any photo.

## Verification

- Every PR: `just lint && just test`, plus rendered previews and UI tests for UI changes.
- After PR 5, milestone 1 by hand on the real library, per `docs/design.md` § Milestones.
