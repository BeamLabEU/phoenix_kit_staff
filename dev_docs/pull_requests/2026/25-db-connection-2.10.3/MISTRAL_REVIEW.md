# Mistral Review — PR #25 + post-#24 `main` audit

PR #25 updates one `mix.lock` entry (`db_connection` 2.10.2 → 2.10.3, security
advisory EEF-CVE-2026-133555). Since the last recorded reviews predate the
direct-to-`main` commits after PR #24, this file also audits them: `f233af4`
(core floor → `>= 3.5.0 and < 4.0.0`), `d8650a4` (blanked-last-translation
fix), `0a1300b` (doc warning), `2d2265a` (README/AGENTS/follow-ups),
`516d6ec` (0.11.2), and the dependency-only bumps `f08c6d1`, `7aca998`,
`3e47568`.

## PR #25

No findings. The diff is a single lockfile line; the new checksum and the
`telemetry` requirement match the published 2.10.3 release, and `mix hex.audit`
on the merged tree reports no retired packages or advisories. `3e47568` had
already applied the identical entry on `main`, so the merge preserved the
lockfile byte for byte.

## Audit of the post-#24 `main` commits

### `f233af4` — core floor raised to 3.5.0

Verified the feature detection is really gone: the only remaining
`Code.ensure_loaded`/`function_exported?` calls in `lib/` and `test/` target
`PhoenixKitLocations*` (the documented soft, runtime-only dep) plus the slots
conformance test. `test_helper.exs` no longer carries the
`:requires_module_chain_check` / `:requires_core_expected_schema` exclusions,
and the pin conformance test pins `>= 3.5.0 and < 4.0.0` with admit/reject
lists. The resolved lock is core 3.10.0, inside the pin.

- **NITPICK (fixed in this review):** two doc spots still dated the new floor
  to pre-3.5.0 cores — `AGENTS.md` called `ModuleChainCheck` "core after
  2.64.1", and `core_slots_conformance_test.exs`'s moduledoc still said the
  slots arrived "after the 2.42.1 release" and advised raising the pin floor
  "once that core release is published". Both now say the `>= 3.5.0` pin
  carries them; the slots test guards against a stale lockfile or an old
  `PHOENIX_KIT_PATH` checkout instead.

### `d8650a4` — blanked last translation surviving a primary-tab save

Traced the full path: `merge_translations_map/2` now always carries the
in-flight map (an empty one casts to no change against the mounted record),
`apply_submitted_translations/2` removes blanked overrides and emptied
languages, and `PersonFormLive.rebase_translations/3` skips the write entirely
when the form's map equals the mounted person's — so a `bio` translation
saved since the form opened survives an untouched save, while a genuinely
blanked last override persists as `%{}`. Checked the interaction with the
server-owned drop: `@translatable_field_atoms` is `[:bio]` only, so
`preserve_primary_fields/3` (which now also carries `nil`, letting a cleared
primary field persist from a language-tab save) cannot re-add `user_uuid`,
`job_title` or the other `@server_owned` columns. New tests in
`multilang_forms_test.exs` cover all four cases. No findings.

### `5120c7f` / `2295634` (PR #24) — marker guard

`up/1` builds its statement list before the guard (a target with no step —
e.g. `version: 0` — raises `FunctionClauseError` even on a database already
past it), flushes queued statements before reading the marker (a chain run
earlier in the same migration file is then visible), and compares against
`min(target, @current_version)` so a database ahead of the code keeps its
marker. All four behaviours have dedicated tests in
`migrations_up_guard_test.exs`. No findings.

- **NITPICK (noted, not changed):** `down/1` stamps whatever non-negative
  target it is given, including one above `current_version/0`. That cannot
  lose data (`down/1` never drops objects) and `up/1` already tolerates a
  database ahead of the code, so I left the semantics alone; recorded here so
  a future version that adds a V2 reconsiders whether `down` should clamp too.

### `2841f5e` — review-fix sweep (spot check)

The media purge now sits in `Staff.delete_person/1` and `bulk_delete/1` on the
rows actually deleted (the `select: p.uuid` on the `delete_all` gives the real
set), `rename_placeholder_email/2` re-reads the user before renaming, and the
employment component's `carry_over/2` keeps a carried-over span's location and
job-title translations from being cleared by the mirror. The one open finding
from the PR #10 Mistral review — context writes accepting trashed people — is
closed: `Skills.assign_skill/3`, `Staff.add_team_person/2`,
`Employments.create/2` and the avatar setters all return
`{:error, :person_trashed}`, tested in `soft_delete_test.exs`.

## Gate

- `mix test`: 688 tests, 0 failures (PostgreSQL integration suite included).
- `mix precommit`: exit 0 — `compile --warnings-as-errors`,
  `deps.unlock --check-unused`, `mix hex.audit`, `format --check-formatted`,
  `credo --strict` (no issues), `dialyzer` (passed).

## Fixes applied by this review

- `AGENTS.md` and `test/core_slots_conformance_test.exs`: stale pre-3.5.0 core
  references from `f233af4` reworded (the two NITPICKs above).
