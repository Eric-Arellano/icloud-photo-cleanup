# Similar shots

## Context

Lands after `library-inventory.md`, and needs its stores, `scan` and the first `prepare` step.
This plan groups frames of one moment into *scenes* and ranks them, so that
`review-and-commit.md` has a keeper to suggest. It adds three `prepare` steps: Vision, "group"
and "suggest". Design: [`docs/design.md`](../../docs/design.md) § What it does, § Who decides
what, and § Architecture and stack (grouping on time-gap sessions, local ML).

Facts from [`docs/spike-findings.md`](../../docs/spike-findings.md) this plan depends on:

- **Vision timing:** all four requests at 1024 px take p50 53 ms, p90 84 ms. That's ~15 min for
  the whole library and ~3 s for a median month.
- **Feature-print distances between photos adjacent in time:**

  | Gap | p10 | p50 | p90 | max |
  | --- | --- | --- | --- | --- |
  | ≤ 3 s | 0.02 | 0.08 | 0.23 | 0.48 |
  | 3–30 s | 0.11 | 0.25 | 0.77 | |
  | 30–120 s | 0.24 | 0.47 | 0.77 | |
  | random | 0.85 | 1.09 | | min 0.73 |

- **A blurred frame can look like a different subject:** a radius-2 blur sat at 0.58 from its
  original. So the threshold within a few seconds has to be loose enough to catch it.
- **Scale:** 2,809 runs of ≥ 2 photos within 120 s (median 3), an upper bound on scenes. 26
  burst sets with 204 frames.
- **PhotoKit doesn't expose** Apple's quality scores or face eye/smile state; Vision's
  aesthetics and face capture quality stand in.

## Decisions

- **Grouping works on time-gap sessions, so month by month equals all at once.** A session is a
  run of photos with no gap longer than the grouping window. `prepare(month)` takes every session
  that *starts* in the month, even one that runs past midnight on the 31st. A scene belongs to
  the month of its first photo.
- **Scene IDs are content-derived**: a hash of the sorted member cloud IDs plus the algorithm
  version, so the same scene has the same ID on any device.
- **Ranking is deterministic.** Taste is left to `on-device-judging.md`, which only sees the
  *ambiguous* tier.
- **Weights are set by hand here** and fitted in `suggestion-tuning.md`.

## PR 1: The Vision adapter

- The `VisionAnalyzer` protocol and its Swift Vision implementation:
  `GenerateImageFeaturePrintRequest`, `CalculateImageAestheticsScoresRequest` (`overallScore`,
  `isUtility`), `DetectFaceCaptureQualityRequest`, `ClassifyImageRequest` and
  `RecognizeTextRequest`. Results are stored with the OS build as their version, as the `prepare`
  step "vision".
- A fake backs the rest of the tests. Real-Vision tests run on synthetic images (Vision needs no
  permission): the same image has distance 0, and a blurred copy is closer than an unrelated
  image. Their timings are logged.

## PR 2: Grouping

- Candidate pairs are photos within N seconds of each other (default 120, tunable). A pair links
  if its feature-print distance is under a threshold that loosens as the gap shrinks. Starting
  points from the spike: ≤ 0.6 within 3 s (where blurred frames sit) and ≤ 0.45 for 3–120 s.
  Random pairs never fell below 0.73.
- Burst sets always form a scene.
- A medoid guard stops A~B~C~D from chaining a whole event into one scene.
- Scenes have at least two members, a content-derived ID, an algorithm version and the parameters
  used.
- Grouping runs per time-gap session, as the `prepare` step "group".
- A debug contact-sheet view of the month's pairs near the threshold.
- Tests:
  - **determinism**: the same input gives the same scenes and IDs;
  - **month by month equals all at once** on the demo library, including its session that
    crosses midnight at a month's end.

## PR 3: Deterministic ranking

- Keepers come first from protection and from the burst's user pick.
- Otherwise each frame gets a composite score: within-scene z-scores of sharpness, Vision
  aesthetics and face capture quality, plus keep-signal boosts (a person's edit, album, legacy
  edit), with penalties for clipped exposure and low face quality.
- Each scene gets a tier: *protected*, *clear* (margin ≥ M and no strong disagreement between
  signals) or *ambiguous*. The `prepare` step "suggest" writes `Suggestion(source: .rules)`.
- Table-driven tests cover each tier rule.

## Verification

- Every PR: `just lint && just test`.
- PR 2, by hand: the contact sheet for one real month, opened only when the person asks, looks
  right at the threshold. Its contents never go in a PR.
