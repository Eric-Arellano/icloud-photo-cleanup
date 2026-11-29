# Suggestion tuning

## Context

Lands after `low-value-photos.md`. By now there are real decisions to compare suggestions with.
This plan measures how often the rules and the on-device judge agree with the person, refits the
hand-set grouping thresholds and ranking weights, decides whether `claude-second-opinion.md` is
worth doing, and adds the monthly run for new photos. Design:
[`docs/design.md`](../../docs/design.md) § Decisions so far (on-device first) and § Working in
short sessions (new photos don't reopen a done month).

Facts from [`docs/spike-findings.md`](../../docs/spike-findings.md) this plan depends on:

- The grouping thresholds in `similar-shots.md` (≤ 0.6 within 3 s, ≤ 0.45 for 3–120 s) came from
  the spike's distance table, not from labelled pairs.
- The on-device model may have a position bias; the two-order disagreement rate is the evidence.

## Decisions

- **Only aggregates leave the app.** The exported report is the one output safe to paste into a
  PR.
- **The gate for `claude-second-opinion.md`:** on close calls, the share of decisions that match
  the on-device pick, compared with the rules alone. If on-device barely beats rules, a stronger
  judge is worth testing.

## PR 1: Agreement report

- An Eval screen compares suggestions with decisions, broken down by source (rules, on-device),
  tier and category, including how often the two-order check disagreed.
- "Export report" writes an aggregate-only `report.md`.

## PR 2: Grouping calibration

- A review screen of pairs near the distance threshold, answered same / different with Y / N.
- Together with the "not similar" labels from the focus view, it picks the thresholds that
  maximize agreement. Ranking weights are refitted the same way.

## PR 3: Monthly run

- On launch, the app scans incrementally and prepares the months that gained photos (only the new
  items, for months already done). Those months show their "✓ · N new" badge.
- The README gets the monthly routine.

## Verification

- Every PR: `just lint && just test`.
- PR 1: the exported report contains no identifiers, names, places or labels from the library,
  only counts and rates.
