# On-device judging

## Context

Lands after `review-and-commit.md`. Rules rank technical quality well, but close calls are about
taste: expressions, the moment, composition. This plan adds Apple's on-device model
(`SystemLanguageModel`, FoundationModels, macOS/iOS 27, Apple Intelligence) as the judge for
*ambiguous* scenes: free, offline, and the photos never leave the device. Design:
[`docs/design.md`](../../docs/design.md) § Who decides what, and § Architecture and stack (the
judge).

Facts from [`docs/spike-findings.md`](../../docs/spike-findings.md) this plan depends on:

- **Capabilities:** `vision`, `guidedGeneration` and `toolCalling` (no `reasoning`), with an
  8,192-token context.
- **It takes image attachments.** Sharp vs. blurred: correct 3/3 with the order swapped, 2–3 s
  warm, 5.8 s cold.
- **12 images fit in one request, even at 1024 px** (4 images 3.5 s, 8 images 5.9 s, 12 images
  15.7 s). A `DynamicGenerationSchema` with a runtime `anyOf` of frame labels works.
- **Possible position bias:** it picked "A" in all six multi-image trials, where A was always
  the same photo.
- `tokenCount(for:)` failed for image prompts from a command-line binary
  (`ModelManagerError 1001`); retry inside the app.
- **FoundationModels is likely unavailable on CI VMs.**

## Decisions

- **On-device first; Claude only if it earns it** (`claude-second-opinion.md`, gated by
  `suggestion-tuning.md`).
- **`Judge` is a protocol**, so later judges (Claude, Private Cloud Compute) slot in behind it.
- **The reply can only name frames in the request**: the schema's `anyOf` lists exactly those
  labels.
- **Disagreement means no suggestion.** Frame order is shuffled, and a close call is asked twice
  in different orders.
- **Every failure degrades to "no suggestion"**, with a one-line reason in the UI: Apple
  Intelligence off, model not downloaded, guardrail refusal, context overflow.
- **Results are cached** by (prompt version, OS build, image hashes).

## PR 1: The judge boundary

- The `Judge` protocol and `AppleOnDeviceJudge`.
- Availability handling, guardrail and context-overflow errors, all → no suggestion with a reason.
- `DynamicGenerationSchema` built per request, order shuffling, and the two-order consistency
  check.
- The response cache.
- A fake judge for the rest of the tests. Real-model tests run on demo images and skip when the
  model is unavailable (CI).
- Measure `tokenCount` for images inside the app, and set the frames-per-request limit from it.

## PR 2: Best-shot judging

- The prompt lives in `Judge/prompts/best_shot.md`, a package resource.
- Frames go in labelled A… at 512–1024 px, each with its deterministic signals as text.
- The schema: `keep` (the label enum), `alsoKeep`, `confidence`, a ≤ 25-word `reason`, and
  `wholeSceneLowValue`.
- It runs only on *ambiguous* scenes, as the `prepare` step "judge", writing
  `Suggestion(source: .onDevice)`. The focus view shows the judge's reason next to the rules'.
- About 5 s per scene in the background. With at most ~2.8k scenes and maybe a third ambiguous,
  that's roughly 75 min over the whole backlog, spread across months.

## Verification

- Every PR: `just lint && just test`; real-model tests run locally, skip on CI.
- Milestone 2 by hand, per `docs/design.md` § Milestones: close calls gain the judge's pick within
  seconds, including with Wi-Fi off.
