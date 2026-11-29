# Agent guide

This repo has no code yet, only its design and plans. `repo-foundation.md` PR 1 replaces this file
with the full guide (hard rules, verifying a change, development principles).

## Where the context lives

- [`docs/design.md`](docs/design.md) is the overall design, and
  [`docs/spike-findings.md`](docs/spike-findings.md) the measurements it rests on. Read the
  sections a plan points to before starting its PR.
- When a PR enacts part of `docs/design.md`, move that part to where it belongs (the README, this
  file, or a comment on the file that enacts it) and delete it from the doc in the same PR. The
  doc is a draft to shrink, not a spec to maintain.

## Claude Code plans

`.claude/plans/` holds a plan per multi-step feature currently in flight: the design, the
decisions behind it, and the PRs it breaks into. Each is named for its feature, so `ls` the
directory before starting a change and read one only when its name covers what you were asked
to do. Each plan's Context names the plan it lands after.

A plan is where the work was headed, not a spec. Where the code has since moved on, the code
wins: say so rather than following the plan into a design it already abandoned.

Plans are deleted, not archived. As each PR lands, fold what it did back into its plan, and the
PR that lands the last one removes the file, so a plan here is always unfinished work. The
cross-plan picture survives in `docs/design.md`.

## Hard rules, already

- **No library data in the repo:** no images, thumbnails, identifiers, names, places or labels
  from the real library, in files, commits or PR text. Aggregate counts are fine.
- **Nothing deletes or edits a photo**, and nothing sends photos or library metadata off the
  device. See `docs/design.md` § Guardrails.
