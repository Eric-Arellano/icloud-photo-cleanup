# Spike findings (2026-11-28/29)

> **What this is.** What a feasibility spike measured and observed before any of this repo's code
> existed. [`design.md`](design.md) and the plans in [`.claude/plans/`](../.claude/plans/) rest
> on these facts; each plan's Context repeats the ones it depends on.
>
> These are a dated record, not a spec: macOS, Xcode and the library all move. When a later PR
> re-measures something, note the new figure next to the old one, or move it to a comment on the
> code it now justifies (a grouping threshold, say) and delete it here. Library figures are
> aggregates only, per the "no library data in the repo" rule in `AGENTS.md` § Hard rules.

The spike was a throwaway SwiftUI app and a command-line probe, both kept outside the repo. It
read aggregates only and deleted nothing.

## Permission and signing

- **The Photos permission is scoped to the app.** Launched with `open`, the app is its own
  "responsible process". macOS prompted for "Photo Cleanup Spike" and nothing else gained access.
- **Signing decides whether the permission survives a rebuild.** With ad-hoc signing, the
  designated requirement is the build's cdhash, so every rebuild re-prompted (observed). With the
  free Personal Team's **Apple Development** certificate, the requirement is bundle ID plus
  certificate CN, and the permission survived code changes and rebuilds (observed three times).
- **Setup gotchas, recorded for the README:**
  - signing in to Xcode doesn't create the certificate (Settings › Accounts › Manage Certificates
    › + › Apple Development);
  - the certificate stays invalid until Apple's *WWDR G3* intermediate is in the login keychain
    (this Mac had only the 2023-expired one).

## The library

- 15,743 photos in your library, plus 758 videos (out of scope), plus 4,703 photos in 8 shared
  albums. Shared-album photos aren't in your library and are out of scope.
- 0 hidden, 129 favorites, 205 screenshots; 5 user albums holding 79 photos; 26 burst sets with 204
  frames.
- Originals in a 200-photo sample: HEIC 57 %, JPEG 41 %, PNG 2 %.
- By year: 2006–2011 ≈ 2.0k, 2013–2020 ≈ 5.7k (2016 ≈ 2.2k), 2021 ≈ 1.6k, 2022 ≈ 2.5k, 2023 ≈ 1.6k,
  2024 ≈ 0.9k, 2025 ≈ 0.5k, 2026 ≈ 0.9k.
- **"Edited" mostly isn't you.** `hasAdjustments` is set on 53 % of photos. The adjustment plist
  (resource `.adjustmentData` read with `PHAssetResourceManager`, ~10 ms each; undocumented keys)
  carries `adjustmentEditorBundleID`. In a 240-photo sample stratified by era:

  | Editor | Share | What it is |
  | --- | --- | --- |
  | `com.apple.camera` | 52 % | processing at capture |
  | `com.apple.OSX.legacy` | 33 % | iPhoto/Aperture-era edits |
  | `com.apple.mobileslideshow`, `com.apple.photos`, `com.apple.Photos` | 12.5 % | edits by a person, in Photos on iPhone or Mac |
  | system | 2.5 % | screenshots, library services |

## What PhotoKit can and can't do

- **PhotoKit doesn't expose:**
  - Apple's internal quality scores, face eye/smile state, scene labels and named people;
  - titles, captions and keywords;
  - who added a Shared Library photo.

  Vision stands in for the first three; the rest are dropped.
- **Burst gotcha:** non-key burst frames appear only with `includeAllBurstAssets = true`, including
  in `fetchAssets(withLocalIdentifiers:)` (0 results without it, 1 with it).
- **Cross-device identity works.** `cloudIdentifierMappings(forLocalIdentifiers:)` mapped 5,000/5,000
  photos in 0.55 s, and 500/500 mapped back in 40 ms. Local identifiers differ per device; cloud
  identifiers (69-character strings) don't.
- **Images:**
  - 512 px thumbnails are always local (p50 1.9 ms);
  - 1024 px is local for 86 % of photos;
  - 2048 px is **not local for 78 %**;
  - **79 % of originals are iCloud-only** (Optimize Mac Storage).

  So grids need no cache, and hero/compare views must download with progress and prefetch. An
  offline iPhone/iPad session needs an explicit offline pack.
- **Album write-back works, including bursts.** Creating an album and adding a normal photo and a
  non-key burst frame took 22 ms; both landed. **Removing from an album works** (11 ms), and the
  photo stays in the library.

## Apple Vision (Swift API)

- All four requests at 1024 px take p50 53 ms and p90 84 ms. That's ~15 min for the whole library
  and ~3 s for a median month.
  - In the 50-photo sample, `isUtility` was set on 11.6 %.
  - `ClassifyImageRequest` has 1,303 labels, including `document`, `receipt`, `screenshot`,
    `whiteboard`, `handwriting`, `sticky_note`, `ticket`, `parking_lot`, `street_sign`, `sign`,
    `newspaper`, `chart`, `diagram`, `map`, `computer_monitor`, `flipchart` and `checkbook`.
- **Grouping evidence**, as feature-print distances between photos adjacent in time:

  | Gap | p10 | p50 | p90 | max |
  | --- | --- | --- | --- | --- |
  | ≤ 3 s | 0.02 | 0.08 | 0.23 | 0.48 |
  | 3–30 s | 0.11 | 0.25 | 0.77 | |
  | 30–120 s | 0.24 | 0.47 | 0.77 | |
  | random | 0.85 | 1.09 | | min 0.73 |

  A radius-2 blur of a photo sat at 0.58 from its original, so a blurry frame can look as different
  as another subject. There are 2,809 runs of ≥ 2 photos within 120 s (median 3), an upper bound on
  scenes.

## Apple's on-device model (FoundationModels, macOS/iOS 27)

- It's available on this Mac. Its capabilities are `vision`, `guidedGeneration` and `toolCalling`
  (no `reasoning`), with an 8,192-token context.
- **It takes image attachments.** Sharp vs. radius-6 blur on a public test image: correct 3/3,
  including with the order swapped, at 2–3 s once warm (5.8 s cold).
- **12 images fit in one request, even at 1024 px** (4 images 3.5 s, 8 images 5.9 s, 12 images
  15.7 s). A `DynamicGenerationSchema` with a runtime `anyOf` of frame labels works, so the reply can
  only name a frame that's in the request.
- Caution: it picked "A" in all six multi-image trials, where the first image was always the same
  photo. That's either a fair pick or position bias. The judging plan must shuffle frame order and
  check consistency.
- `tokenCount(for:)` failed for image prompts from a command-line binary (`ModelManagerError
  1001`); retry it inside the app.
- **Private Cloud Compute** (`PrivateCloudComputeLanguageModel`, a larger model with `reasoning`,
  free within a per-user quota) reports available, but calls failed (`ModelManagerError 1046`). It
  requires the paid program, App Store Small Business Program enrollment and an entitlement Apple
  grants on request, so it's a possible future judge only.

## Accounts, CI and tooling

- **Free Personal Team limits:** iPhone/iPad builds expire after 7 days, and there's no iCloud
  capability (so no CloudKit and no iCloud Drive container) and no TestFlight. The paid program
  ($99/yr) lifts all of these.
- **CI:** GitHub's `runs-on: xcode-27` image (GA 2026-10-15) runs macOS 27.0.1 with Xcode 27.0, 27.1
  (default) and 27.2, at `/Applications/Xcode_27.2.app`. Pin 27.2, which is this Mac's build (27B52).
  FoundationModels is likely unavailable on CI VMs, so those tests skip themselves.
  - **Vision on the runner** (one synthetic 256 px image, 2026-11-29): feature prints, aesthetics
    scores, classification and face capture quality work. `RecognizeTextRequest` fails with
    `e5rtError("e5rt_e5_compiler_compile call failed", 11)`, so text-recognition tests skip on CI.
    The aesthetics score differed from this Mac's in the third decimal (0.604 vs 0.599), so tests
    compare Vision scores with a tolerance, or by order, never exactly.
- **This Mac:** Xcode 27.2, Swift 6.4.2, `swift format` 6.4.4 (bundled), and the Apple Development
  certificate (Personal Team). The iPhone and iPad meant for `mobile-review.md` are on iOS 27
  with Apple Intelligence.
- **Xcode's agent tooling:**
  - `xcrun mcpbridge` exposes Xcode's tools to external agents: build with structured errors,
    tests, rendering SwiftUI previews to PNG, LLDB, documentation, and simulator interaction. It
    needs Xcode open with Settings › Intelligence › "Allow External Agents to Use Xcode Tools".
    `xcrun mcp-server` is the headless variant (`sudo` to enable).
  - Xcode exports a Claude Code plugin, `xcode-integration` (`xcrun agent plugin path
    --plugin-format claude`), with the MCP config plus 16 Apple-written skills, among them
    `swiftui-specialist`, `swiftui-whats-new-27`, `modernize-tests`, `xctrace`,
    `device-interaction`, three accessibility auditors and `audit-xcode-security-settings`.
  - Xcode also has its own built-in Claude Agent.
- **Sibling repos** (the author's other agent-driven projects, in SvelteKit/TS) set these
  conventions, kept where they aren't language-specific:
  - `AGENTS.md` + one-line `CLAUDE.md`;
  - plans in `.claude/plans/` as design-doc prose with `## PR N` sections, routed by filename and
    deleted when done;
  - the `format-file.sh` PostToolUse hook and deny-by-default `settings.json`;
  - vendored skills and SHA-pinned CI;
  - fakes at every external boundary, and no test that reaches the network.
