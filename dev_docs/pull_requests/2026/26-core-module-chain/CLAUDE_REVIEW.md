# PR #26 — Read the migration version through core's ModuleChain: review record

**Author:** Max Don
**Reviewer:** Claude (Opus 5.6)
**Merge:** `c1eec73`, on core 3.15.0 (the release that carries `ModuleChain`)
**On GitHub:** closed by its author as folded into #27 minutes before this merge was pushed. The commit is the same; #27 is reviewed in `27-core-components/`.
**Verdict:** correct, and the right direction. Merged together with the core floor it was waiting for. Three improvements applied on top.

Evidence: **run** means a test fails without the fix; **read** means source reading only.

## Findings

### IMPROVEMENT - HIGH: the PR does not compile on the floor it was written against (read)

`PhoenixKit.Migrations.ModuleChain` first ships in core 3.15.0, and `mix.exs` admitted 3.14.1. A host on 3.14.1 would resolve this module and then crash in `mix phoenix_kit.update`. The PR body says so and asks for the bump at merge.

Fixed: floor raised to `>= 3.15.0 and < 4.0.0` in `mix.exs`; `core_pin_conformance_test.exs` now rejects 3.14.1 and 3.14.9. `AGENTS.md` updated.

### IMPROVEMENT - MEDIUM: the behaviour the PR changes had no test (run)

The version tests pin every answer that stays the same. The one that changes, a failed catalog read raising instead of reading as 0, was covered by none of them: all ten pass against the old reader too, as the PR table shows.

Fixed: three tests read through a repo that returns an error, raises, or exits. All three fail against the old reader ("nothing was raised").

### IMPROVEMENT - MEDIUM: the version tests were excluded from every default run

They were tagged `:needs_unreleased_core` and excluded in `test_helper.exs`. With the floor at 3.15.0 the reason is gone, and leaving the tag would have kept them off permanently.

Fixed: tag and exclusion removed.

### NITPICK: the marker was read by core and still written by hand

`up_statements/2` and `down_statements/2` each built the `COMMENT ON TABLE` string themselves, beside a reader that now lives in core. Both go through `ModuleChain.version_comment/3` with the same `@marker` options. The emitted SQL is unchanged.

### NITPICK: the PR body overstates the risk for this module

It says a wrongly written V1 migration has a rollback that drops the tables. That holds for other modules. Here `down/1` only rewrites the marker and never drops a table (pinned in `migrations_test.exs`), so the cost was a spurious migration file. Nothing to change.

## Checked, no finding

- Marker format, the version table and the "unmarked reads 0" rule are unchanged, so no installed site re-runs or skips a version.
- Core's callers survive the raise: `PhoenixKit.Migrations.Modules` rescues and catches around `migrated_version_runtime/1`.
- Core's prefix rule is stricter (lower case, length cap), but core's own install refuses the same prefixes.
- `up/1` still flushes before it reads, and the read uses the migration's repo, so the #24 marker guard holds.
- `phoenix_kit_projects` calls only `up/1` through its dependency chain; its contract is unchanged.

## Core 3.15.0 against the already merged PRs

#1 to #25 were reviewed earlier; this pass checked the result of them against 3.15.0.

- **Fixed: `mix precommit` failed on `main`.** The lock update to `bcrypt_elixir` 4.0.0 (`139317e`) left `comeonin` behind, which nothing depends on any more, and `deps.unlock --check-unused` stopped the gate. Entry removed.
- The full suite passes on 3.15.0 (702 tests after #27, none excluded).
- **Not adopted: `Multilang.language_entry/3`**, public since 3.15.0 and close to `L10n.language_entry/2`. Core's returns only entries that are maps. A skill's selector and option `translations` hold plain strings (`%{"et" => "Algaja"}`), so through core's version every translated option name would read as missing. The local function stays.
- **Not adopted: `Utils.Date.for_viewer/3`**. It formats by the site's date settings, which would change how dates on every staff page look. That is a product decision, not a compatibility fix.
