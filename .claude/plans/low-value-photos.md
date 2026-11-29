# Low-value photos

## Context

Lands after `on-device-judging.md`. The second kind of clutter: screenshots that did their job,
receipts, parking spots, whiteboards, pocket shots. A cheap deterministic net catches candidates,
the on-device judge sorts the ambiguous ones and flags anything that might be sentimental, and
the person confirms a page of thumbnails at a time. Design:
[`docs/design.md`](../../docs/design.md) § What it does, § Who decides what (the sentimental
hint), and § UX (Low-value).

Facts from [`docs/spike-findings.md`](../../docs/spike-findings.md) this plan depends on:

- 205 photos carry the screenshot subtype.
- `isUtility` was set on 11.6 % of a 50-photo sample, so roughly 1.8k photos.
- `ClassifyImageRequest` has 1,303 labels, including `document`, `receipt`, `screenshot`,
  `whiteboard`, `handwriting`, `sticky_note`, `ticket`, `parking_lot`, `street_sign`, `sign`,
  `newspaper`, `chart`, `diagram`, `map`, `computer_monitor`, `flipchart` and `checkbook`.
- The on-device model takes up to 12 images per request.

## Decisions

- **The net is high-recall; the judge and the person supply precision.**
- **Photos with a human face never appear here** (the sentimental hint). They can still lose a
  scene to a sharper frame in similar shots.
- **Nothing is decided by omission.** Tiles start marked ✕ unless the judge flagged a sentimental
  risk or said "unsure", and "done with page" records a decision for every tile, delete or keep.

## PR 1: Candidate net (deterministic)

- Sources:
  - the screenshot subtype;
  - Vision labels from an allowlist chosen from the taxonomy above;
  - `isUtility`;
  - technical failures: very dark, very blurry with no faces, near-uniform.
- Exclusions: protected photos, the sentimental hint, and assets already decided in a scene.
- Each candidate gets a category: Screenshots · Documents & receipts · Accidental (dark, blurry,
  pocket) · Utility (parking, signs, products) · Saved images & memes · Unsure. The month's
  "suggest" step writes `source: .rules` candidates.

## PR 2: On-device judging of candidates

- Requests carry up to 12 images at 512 px, each with context: date, Vision labels, recognized
  text (truncated), screenshot flag. Recognized text is what tells a meme from a screenshot of a
  text from Mom.
- The schema per image: `category` enum, `suggestion` (delete / keep / unsure),
  `sentimentalRisk`, and `reason`.
- Runs as part of the month's "judge" step, with the same caching and failure handling as
  best-shot judging.

## PR 3: Triage grid UI

- Category tabs; risky and unsure tiles come first, unmarked.
- Click/space toggle, shift-click range, ⏎ lightbox, D done with page. Hover shows the judge's
  reason.
- UI tests on the demo library, including that done-with-page records every tile.

## Verification

- Every PR: `just lint && just test`, plus previews and UI tests for PR 3.
- Milestone 3 by hand, per `docs/design.md` § Milestones.
