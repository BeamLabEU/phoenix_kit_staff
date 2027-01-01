# PR #28 — Use core's language_entry and long time ago: review record

**Author:** Max Don
**Reviewer:** Claude (Opus 5.6)
**Head reviewed:** `79aba5b`, merged locally with `main` (`5cd7f4d`). The PR is open and was not merged.
**Verdict:** right direction, not mergeable yet. It needs the core release that carries BeamLabEU/phoenix_kit#1173, and the floor raised to it in the same merge. One performance regression to fix first.

Evidence: **run** means observed by running the code; **read** means source reading only.

Nothing was fixed on `main`, because none of this code is there. The findings are for the PR branch, or for the merge.

## Findings

### IMPROVEMENT - HIGH: the PR leaves the core floor at 3.15.0, where it breaks (run)

`mix.exs` still admits core 3.15.0. On that version:

- The Events tab crashes for any person with at least one logged event: `UndefinedFunctionError` on `PhoenixKit.Utils.Date.ago/2`.
- Translated skill selector and option names silently fall back to the primary name. Core 3.15.0 ignores the unknown `values:` option and returns map entries only.

The suite on the Hex pin has four failures: three in `schemas/skill_test.exs`, one in `web/person_events_component_test.exs`. `mix precommit` fails at its first step, on the undefined-function warning.

The PR body says to merge after the core release, but not that the floor has to move. At merge, with `X` the first core release carrying #1173:

- `mix.exs`: `>= X and < 4.0.0`, with its comment; `mix.lock` updated.
- `test/core_pin_conformance_test.exs`: 3.15.x moves from `@must_admit` to `@must_reject`; moduledoc and messages updated.
- `AGENTS.md`: every mention of the 3.15.0 floor.

### IMPROVEMENT - MEDIUM: every translated read now looks up the primary language (run)

`siblings: lang != primary_language()` is evaluated before the lookup. The old code asked for the primary language only after the exact and base codes had both missed and a sibling existed.

Counted with Languages on and no settings cache (the test environment), for an entry stored under the exact code:

| | settings reads per lookup |
|---|---|
| lookup with the primary check deferred (as `main` does) | 0 |
| this PR | 3 |

In production these are cache reads, not queries, but each one is a synchronous call to the single settings cache process (`PhoenixKit.Cache.get*` is a `GenServer.call`). `localized_<field>/2` runs per field per row on every list, and per option on the skill pages, so the calls add up on the path that usually hits.

Suggested fix, which keeps the same answers:

```elixir
def language_entry(entries, lang) when is_map(entries) and is_binary(lang) do
  Multilang.language_entry(entries, lang, values: :any, siblings: false) ||
    sibling_entry(entries, lang)
end

# Asked only when the exact and base codes both missed.
defp sibling_entry(entries, lang) do
  if lang != primary_language(), do: Multilang.language_entry(entries, lang, values: :any)
end
```

The exact-hit row for "deferred" above was measured with this shape. A full miss still reads the primary language, even when there is no sibling to find.

### IMPROVEMENT - MEDIUM: the `:needs_unreleased_core` tag has to go at merge

It excludes the whole `language_entry/2` block, including the cases that pass on any core. Once the floor moves there is no reason for it, and leaving it would keep the tests off for good (the same point as in `26-core-module-chain/`). Remove the `@describetag` and its comment, and the block in `test_helper.exs`.

### IMPROVEMENT - MEDIUM: the wording the PR changes has no test

The events component test asserts the label, never the time. It fails on core 3.15.0 only because the function is missing; a wrong style (`ago/1`, "2d ago") would pass. Worth one test with an event two days old ("2 days ago") and one twelve days old (a date, not "12 days ago").

### NITPICK: the row and its tooltip now order the date differently (run)

An event twelve days old shows "20 Dec 2026", with the title "Dec 20, 2026 · 13:28". The title comes from `L10n.format_date/1`, the order the rest of Staff uses. Readable either way; no change needed here.

### NITPICK: "just now" in Estonian becomes "just nüüd" (read)

The module's own translation was "äsja"; core's is "just nüüd", which reads closer to "right now". If it is worth changing, that belongs in core's catalog.

## Checked, no finding

- The two lookups agree on exact, base and sibling order, and both take the lexicographically first sibling. The one difference is an improvement: a `nil` under the exact code no longer hides the base entry.
- The catalogs lose exactly the four msgids the PR names. Everything else in the 600-line catalog diff is source references.
- Core at #1173 has all plural forms of the three long strings in `et` and `ru`, with the same text as the ones removed here.
- Keeping the public `L10n.language_entry/2` is right: `Skill` and the `localized_*` readers call it, and the primary-language rule lives there.

## Verification

| Against | Result |
|---|---|
| Core #1173 (`4efc7c803`), `--include needs_unreleased_core` | 704 tests, 0 failures. Compiles with `--warnings-as-errors`; `credo --strict` clean; dialyzer reports nothing in `lib/` (run in the test environment, where it does flag ExUnit internals in `test/support`) |
| Hex core 3.15.0 | 4 failures, listed above; one compile warning |
