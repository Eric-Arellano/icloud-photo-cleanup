# Claude second opinion

## Context

**Lands only if `suggestion-tuning.md` shows the on-device judge is clearly worse than the person
on close calls.** It's a decision in itself, because it adds a network entitlement to an app that
otherwise has none, and sends photos to Anthropic. Until then it's the record of what such a judge
would look like. Design: [`docs/design.md`](../../docs/design.md) § Decisions so far (on-device
first), and [`AGENTS.md`](../../AGENTS.md) § Hard rules (nothing leaves the device).

## Decisions

- **Opt-in per month** ("Ask Claude about this month's close calls"), never a default.
- **It sits behind the existing `Judge` protocol**, so the review UI doesn't change.
- **A first-party `URLSession` client**, since there's no Swift SDK, built from the claude-api
  skill's HTTP shapes. Check the model, pricing and API shapes against that skill when this
  starts; the figures below are from 2026-11.
- **The network entitlement and the README section** "What it sends to Anthropic" land in the
  same PR.

## PR 1: `AnthropicJudge`

- Messages, Batches and `count_tokens`.
- Model: `claude-opus-5-5`, adaptive thinking, explicit `output_config.effort`. Structured output
  via `output_config.format` with the frame-label enum. `fallbacks: "default"` on interactive
  calls (Batches rejects it). Check `stop_reason`.
- The API key lives in the Keychain.
- Cost controls: a price table that refuses unknown models ($4 / $20 per MTok), costs in
  micro-USD, a ledger, the response cache, a per-month estimate and an auto-approve cap.
  Interactive calls serve the current month; the Batch API serves months ahead.
- Expected cost: about $0.02 per scene batched and $0.04 interactive, so $20–35 for the whole
  backlog.
- README § "What it sends to Anthropic".

## Verification

- `just lint && just test`, with every Anthropic call behind a fake; no test reaches the network.
- By hand: one month's close calls, with the ledger's total checked against the estimate.
