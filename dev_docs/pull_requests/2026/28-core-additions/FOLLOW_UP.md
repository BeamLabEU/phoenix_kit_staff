# PR #28 — follow-up

Merged without waiting for the next core release, adapted to core 3.15.0. The core floor stays at 3.15.0.

| Finding (`CLAUDE_REVIEW.md`) | Resolution |
|---|---|
| Breaks on core 3.15.0 | Both call sites adapted. `L10n.language_entry/2` uses core's lookup with each entry wrapped in a map, because 3.15.0 returns map entries only. The events feed keeps the module's own "time ago" and its four msgids: that half of the PR is undone for now. |
| Primary language read on every lookup | Fixed: asked for only once the exact and base codes have both missed. A test covers the primary-language rule, which had none. |
| `:needs_unreleased_core` tag | Removed, with its block in `test_helper.exs`. The lookup tests run by default. |
| No test for the "time ago" wording | Added: "just now", "2 days ago", and a date past a month. |
| Row and tooltip order the date differently | Does not apply while the module's own code stays. |
| Estonian "just now" | Does not apply while the module's own msgid stays. |

## Open, once the floor moves to the core release that carries phoenix_kit#1173

- `L10n.language_entry/2`: pass `values: :any` and drop `wrap_entries/1`.
- `PersonEventsComponent.relative_time/1`: `PhoenixKit.Utils.Date.ago(dt, :long)`, drop the four msgids. This changes events a week to a month old from "12 days ago" to a date, so the new test needs its last case adjusted.
