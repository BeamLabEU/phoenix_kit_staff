# Claude Review — pre-0.12.0 audit of `v0.11.2..main`

Scope: everything since the 0.11.2 tag. The Mistral review in this folder
covers PR #25 and the post-#24 commits up to `3e47568`. That leaves `8855774`
(lockfile only), plus another pass over the whole range against the
dependencies it now resolves.

## Findings

- **NITPICK (fixed):** `PersonShowLive`'s comment on `use PhoenixKitComments.Embed`
  said the hook "halts only `:leaf_changed`". Since comments 0.7, which the
  lock now resolves (0.8.0), it also forwards and halts `{:leaf_suggest, …}`
  for the `@`/`#` mention typeahead. The comment and AGENTS.md's Comments tab
  note now say so. No code change: the hook is the library's, and the
  catch-all `handle_info/2` never sees either message.
- **Checked, no finding:** `phoenix_kit_comments ~> 0.5` against the new core
  floor. 0.5.0 requires core `>= 2.65.0 and < 4.0.0` and 0.6.0–0.8.0 require
  `>= 3.5.0 and < 4.0.0`, so every admitted comments release still resolves
  with every admitted core. The attrs `PersonShowLive` passes (`id`,
  `resource_type`, `resource_uuid`, `current_user`) are unchanged through
  0.8.0. Passing `pk_scope` was considered and left out: a host that passes it
  owns its freshness at event time, while without it the component rebuilds
  the scope for every write.
- **Checked, no finding:** the only remaining `Code.ensure_loaded` /
  `function_exported?` checks target the soft `phoenix_kit_locations` dep and
  the slots conformance test, so none guards a core older than 3.5.0. The
  remaining "core 2.x" mentions (README, AGENTS.md) describe hosts whose 2.x
  chain created the tables, which still matters for V1's adopt path.

## Release prep

- `@version` 0.12.0 (a minor bump: the raised core floor makes hosts on core
  older than the floor unable to resolve this release); CHANGELOG entry; README
  install snippet `~> 0.12`.
- Core floor then raised to `>= 3.11.0 and < 4.0.0` at the maintainer's
  request, with the lock on core 3.11.0 (which pulls Leaf 0.14.1). Core 3.11.0's
  changelog removes `<.aws_region_select>` and the CDN-fallback setting and moves
  General settings to `/admin/settings/general`; this module uses none of
  them. `core_pin_conformance_test.exs`, AGENTS.md and the CHANGELOG entry
  follow the new floor.

## Gate

- `mix test`: 688 tests, 0 failures (PostgreSQL integration suite included).
- `mix precommit`: passed (compile `--warnings-as-errors`, unused-lock check,
  `hex.audit`, format, `credo --strict`, dialyzer).
- `mix docs`: no warnings.
