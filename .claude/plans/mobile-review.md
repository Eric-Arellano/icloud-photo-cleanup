# Mobile review

## Context

Lands after `suggestion-tuning.md`. Review on an iPhone and iPad (iOS 27, Apple Intelligence),
including offline on flights and the subway. The Mac design kept four things portable for this:
no AppKit in the package, review state keyed by cloud identifiers, an append-only mergeable
decision log, and the irreplaceable data in its own small store. Design:
[`docs/design.md`](../../docs/design.md) § Decisions so far (Mac first, phone-ready) and
§ Architecture and stack (identity, storage).

Facts from [`docs/spike-findings.md`](../../docs/spike-findings.md) this plan depends on:

- **Free Personal Team limits:** iPhone/iPad builds expire after 7 days, and there's no iCloud
  capability (no CloudKit, no iCloud Drive container) and no TestFlight. The paid program
  ($99/yr) lifts all of these.
- **Cloud identifiers are stable across devices**; local identifiers aren't.
- **79 % of originals are iCloud-only, and 2048 px is not local for 78 %**, so offline review
  needs an explicit offline pack.
- **Private Cloud Compute** needs the paid program, App Store Small Business Program enrollment
  and an entitlement Apple grants on request.

## Decisions

- **Starts with the paid program decision**, deferred until now:
  - **free:** builds expire after 7 days and are reinstalled from Xcode (wirelessly works); sync
    goes through an iCloud Drive folder the person picks;
  - **paid, $99/yr:** builds last a year, TestFlight, CloudKit sync, and the option of a Private
    Cloud Compute experiment.
- **Merging is simple because the log is append-only:** the latest decision per photo wins, and
  month status is last-writer-wins.

## PR 1: iOS/iPadOS target

- A new target sharing the package. Touch focus view (tap to pick the keeper, swipe through
  scenes), quick confirm on iPad, and iPad keyboard shortcuts through the same reducer.
- UI tests on the simulator through Xcode's device-interaction tools, on the demo library.

## PR 2: Sync of the Decisions store

- **Paid:** SwiftData's CloudKit configuration, or `CKSyncEngine`.
- **Free:** append-only JSON-lines logs, one file per device, in a user-picked iCloud Drive folder
  (security-scoped bookmark), merged on read.

## PR 3: Offline pack

- "Make the next N months available offline" downloads 1024/2048 px images into the app's cache
  directory and shows the size.
- Decisions made offline queue and sync later.

## PR 4: Where months get prepared

- Either sync scenes and suggestions from the Mac (their IDs are content-derived), or let the
  phone prepare months itself (Vision and the on-device model run there too). Decide from how much
  the two differ on the demo library.

## Verification

- Every PR: `just lint && just test`, plus simulator UI tests.
- Milestone 4 by hand, per `docs/design.md` § Milestones.
