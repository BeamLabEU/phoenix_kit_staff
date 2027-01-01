# PR #27 — Use core's shared pieces: migration reader and components: review record

**Author:** Max Don
**Reviewer:** Claude (Opus 5.6)
**Merge:** `4f43dbb`, on core 3.15.0
**Verdict:** good. One layout defect in the new teams table, fixed here.

The migration reader was folded in from #26 and is reviewed in `26-core-module-chain/`. `main` already held that version with its review fixes, so the merge conflicts in those files were resolved to `main`. The dependency update matched the lock already on `main`. What this merge adds is the component swaps.

Evidence: **run** means a test fails without the fix; **read** means source reading only.

## Findings

### BUG - MEDIUM: a long team name drops the Department column (run for the markup, read for the layout)

The teams table on the person page became a `fit` table with `lead` on the header cell only. Core asks for it on the header **and** the body cell: an unmarked body cell is `whitespace-nowrap`, so a long name widens the table instead of truncating, and the `TableFit` hook then drops Department, the one column with a priority.

Fixed: `lead` on the body cell, and `block truncate` on the link inside it. Test: `web/person_teams_table_test.exs`.

### NITPICK: the `L10n` moduledoc described code the PR removed

It told readers not to collapse the twelve `gettext/1` month calls, which are now one `defdelegate`. Updated to name core's function.

## Checked, no finding

- `Utils.Date.short_month/1` uses the same msgids and the same backend (`PhoenixKitWeb.Gettext`) as the copy it replaces, so `et` and `ru` labels do not change.
- `<.drag_handle>` keeps the `.pk-drag-handle` class that `sortable_handle` selects, and keeps the translated label. The option rows keep their own handle, with a different icon, on purpose.
- Keeping `L10n.language_entry/2` is right: core's version returns only map entries, and skill option translations are plain strings.
