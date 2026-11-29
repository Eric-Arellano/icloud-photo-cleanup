# Library inventory

## Context

Lands after `repo-foundation.md`. This is the facts layer every later step reads: what's in the
library, what's protected, which past choices count as keep signals, and the images and cheap
metrics that grouping and ranking start from. Design: [`docs/design.md`](../../docs/design.md)
§ Who decides what, and § Architecture and stack (identity, storage, preparing one month at a
time, the library boundary, images).

Facts from [`docs/spike-findings.md`](../../docs/spike-findings.md) this plan depends on:

- **Scale:** 15,743 photos in the library (plus videos and shared-album photos, both out of
  scope); 129 favorites, 205 screenshots, 0 hidden; 26 burst sets with 204 frames. Originals are
  mostly HEIC and JPEG.
- **"Edited" mostly isn't the person.** `hasAdjustments` is set on 53 % of photos. The
  adjustment plist (`.adjustmentData` via `PHAssetResourceManager`, ~10 ms each, undocumented
  keys) carries `adjustmentEditorBundleID`: `com.apple.camera` 52 % (capture processing),
  `com.apple.OSX.legacy` 33 % (iPhoto/Aperture era), `com.apple.mobileslideshow` /
  `com.apple.photos` / `com.apple.Photos` 12.5 % (a person's edit), system 2.5 %.
- **Burst gotcha:** non-key frames appear only with `includeAllBurstAssets = true`, including in
  `fetchAssets(withLocalIdentifiers:)`.
- **Cross-device identity works.** `cloudIdentifierMappings(forLocalIdentifiers:)` mapped
  5,000/5,000 in 0.55 s, and back 500/500 in 40 ms. Local identifiers differ per device.
- **PhotoKit doesn't expose** titles, captions, keywords, named people, or who added a Shared
  Library photo.
- **Images:** 512 px thumbnails are always local (p50 1.9 ms); 1024 px is local for 86 %;
  2048 px is not local for 78 %; 79 % of originals are iCloud-only.

## Decisions

- **Two SwiftData stores** behind a narrow `Store` API: the small, irreplaceable Decisions store
  (CloudKit-compatible models from day one) and the rebuildable Library cache. Background writers
  are `@ModelActor`s. A `VersionedSchema` and `SchemaMigrationPlan` from v1; both store files are
  copied aside before every migration.
- **SwiftData proves itself in PR 1, or gets swapped for GRDB** behind the same `Store` API before
  anything else depends on it. The risk for agent-driven work is that SwiftData mistakes surface
  as runtime crashes, which in-memory tests and the narrow API contain.
- **Photos are keyed by cloud identifier** in every table that records a choice. The
  `localIdentifier` is only a cache column.
- **Protected means favorites only.** Edits and album membership are keep signals: a person's edit
  (in Photos on iPhone or Mac, or a non-Apple editor) is a strong boost, album membership a boost
  with the album name shown, a legacy edit a mild boost. Camera processing and unreadable
  adjustment info count for nothing.
- **Hidden and shared-album photos are excluded at the source.**
- **Images come from PhotoKit, not a disk cache.**

## PR 1: Stores, keep signals, `scan`

- The two SwiftData stores, the `Store` API, `@ModelActor` writers, the versioned schema, and
  copy-aside backups before migration. Tests use in-memory `ModelConfiguration`s.
- `Protection` and `KeepSignals`: pure functions that return their reasons. Table-driven tests
  cover:
  - favorite → protected;
  - a person's edit → strong boost;
  - a legacy edit → mild boost;
  - a camera adjustment → nothing;
  - unreadable adjustment info → nothing.
- `scan` from `PhotoLibrarySource`, run against `DemoLibrary`: an incremental upsert by cloud
  identifier. New assets get `firstSeenAt`, which later drives "new since done". Assets that
  vanished get `goneAt`. Every run logs before/after counts.

## PR 2: The PhotoKit adapter

- `PhotoKitLibrary` in the app target, with the authorization flow; the first-run screen explains
  why it asks. It fetches with `includeAllBurstAssets` and excludes hidden and shared-album
  assets.
- Fields: cloud identifiers mapped in bulk; dates; favorite; screenshot subtype; burst ID and
  selection; location presence; pixel size; user-album membership; and the edit classification
  from the adjustment plist's editor bundle ID.
- Incremental scans through `PHPersistentChangeToken`.
- A Diagnostics screen showing counts only. It's this PR's manual check, run by the person, not
  an agent.

## PR 3: Images and cheap metrics, the first step of `prepare`

- `prepare(month)`, `PrepareStep` and the `PrepareQueue` actor, with one step: images and metrics.
  Each step records its completion and version, so a crash or a new algorithm redoes only what's
  stale. Jobs survive a restart, and the UI can observe progress. Months are cut in local time.
  Later plans each add a step.
- The image service: `PHCachingImageManager` for grids (512 px), a 2048 px hero with network
  access, download progress and prefetch.
- Sharpness (Laplacian variance with Accelerate/vImage), exposure (luminance histogram) and dHash
  on 1024 px images, each stored with a `metricsVersion`. A re-run is a no-op unless a version
  changed.

## Verification

- Every PR: `just lint && just test`.
- PR 2, by hand on the real library: the Diagnostics counts match the spike's aggregates above
  (allowing for photos added since).
- PR 3: preparing a demo month twice does no work the second time; bumping `metricsVersion` redoes
  only that step.
- PR 3, by hand on the real library: a 2048 px hero of an iCloud-only photo downloads with no
  network entitlement (moved here from `repo-foundation.md`, which set the sandbox up).
