defmodule PhoenixKitStaff.L10n do
  @moduledoc """
  Tiny locale-aware date/time formatting helpers used by the staff UI.

  Unlike `Calendar.strftime(d, "%b %d, %Y")`, the output of these helpers
  is safe to translate: the three-letter month labels and the surrounding
  string template all go through Gettext, so a German locale produces
  `15. Jan 2025` (or whatever the translator wrote) instead of a hardcoded
  English ordering.

  Month names are core's (`PhoenixKit.Utils.Date.short_month/1`), translated
  in core's catalog.
  """

  # Date templates are core's (translated once for the whole workspace); the two
  # strings core does not carry go through this module's own backend explicitly
  # (`gettext_with_backend/3`, still extractable).
  use Gettext, backend: PhoenixKitWeb.Gettext

  alias PhoenixKit.Utils.Multilang
  require Gettext.Macros

  @doc "Formats a `Date`/`DateTime` as `Mon DD, YYYY`. Returns `nil` for nil."
  @spec format_date(Date.t() | DateTime.t() | NaiveDateTime.t() | nil) :: String.t() | nil
  def format_date(nil), do: nil

  def format_date(%DateTime{} = dt),
    do: dt |> DateTime.to_date() |> format_date()

  def format_date(%NaiveDateTime{} = dt),
    do: dt |> NaiveDateTime.to_date() |> format_date()

  def format_date(%Date{} = d),
    do: gettext("%{month} %{day}, %{year}", month: short_month(d.month), day: d.day, year: d.year)

  @doc "Formats as `Mon DD` (no year). Useful for near-term dates."
  @spec format_month_day(Date.t() | DateTime.t() | nil) :: String.t() | nil
  def format_month_day(nil), do: nil

  def format_month_day(%DateTime{} = dt),
    do: dt |> DateTime.to_date() |> format_month_day()

  def format_month_day(%Date{} = d),
    do:
      Gettext.Macros.gettext_with_backend(PhoenixKitStaff.Gettext, "%{month} %{day}",
        month: short_month(d.month),
        day: d.day
      )

  @doc """
  The active content language for multilang reads: the full dialect the request
  resolved to (`Multilang.current_locale/0`), or `nil` when it can't be resolved.
  Pass it to the schema `localized_<field>/2` helpers; a `nil` lang returns the
  primary column, so a missing/unset locale degrades to the denormalized value.

  Not the Gettext locale: that is downgraded to a catalogue's base code (`es` for
  `es-ES`), while a form stores under the language tab's code.
  """
  @spec current_content_lang() :: String.t() | nil
  def current_content_lang do
    Multilang.current_locale()
  rescue
    _ -> nil
  end

  @doc """
  The entry of `entries` for `lang`: the exact code, else the base code, else
  the first same-base dialect. Language codes differ per host and per language
  (core registers `et` but `es-ES`) and the skill seeds are stored under bare
  `et`/`ru`, so an exact lookup alone misses.

  An entry is a field map (a `translations` column) or a string (a skill
  option's translated name). Core's `PhoenixKit.Utils.Multilang.language_entry/3`
  does the lookup.

  A viewer on the primary language gets no sibling: their text is the primary
  column, which another dialect's override must not replace.
  """
  @spec language_entry(map(), String.t() | nil) :: map() | String.t() | nil
  def language_entry(entries, lang) when is_map(entries) and is_binary(lang) do
    wrapped = wrap_entries(entries)

    case Multilang.language_entry(wrapped, lang, siblings: false) || sibling_entry(wrapped, lang) do
      %{entry: entry} -> entry
      nil -> nil
    end
  end

  def language_entry(_entries, _lang), do: nil

  # Core 3.15 returns map entries only, so each entry is looked up inside a map.
  # From the core release with `language_entry/3`'s `values:` option, pass
  # `values: :any` and drop the wrapping.
  defp wrap_entries(entries) do
    for {code, entry} <- entries, is_map(entry) or is_binary(entry), into: %{} do
      {code, %{entry: entry}}
    end
  end

  # The primary language is a settings read, so it is asked for only once the
  # exact and base codes have both missed.
  defp sibling_entry(wrapped, _lang) when wrapped == %{}, do: nil

  defp sibling_entry(wrapped, lang) do
    if lang != primary_language(), do: Multilang.language_entry(wrapped, lang)
  end

  defp primary_language do
    Multilang.primary_language()
  rescue
    _ -> nil
  catch
    :exit, _ -> nil
  end

  @doc """
  True when `translations` matches the documented JSONB shape:

      %{optional(String.t()) => %{optional(String.t()) => String.t()}}

  i.e. an outer map keyed by language code (`"es-ES"`) whose values
  are maps keyed by translatable field name (`"name"`) with string
  values. `%{}` and `nil` are valid (empty / unset). Used by every
  staff schema with a `translations` column so a programmatic caller
  can't persist garbage that the read helpers would silently fall
  back through.

  Same contract as `PhoenixKitProjects.L10n.valid_translations_shape?/1`.
  """
  @spec valid_translations_shape?(any()) :: boolean()
  def valid_translations_shape?(nil), do: true

  def valid_translations_shape?(map) when is_map(map) do
    Enum.all?(map, fn
      {lang, fields} when is_binary(lang) and is_map(fields) ->
        Enum.all?(fields, fn
          {k, v} when is_binary(k) and (is_binary(v) or is_nil(v)) -> true
          _ -> false
        end)

      _ ->
        false
    end)
  end

  def valid_translations_shape?(_), do: false

  @doc """
  Changeset guard for a `translations` JSONB column. When the cast
  produced a `:translations` change that doesn't match
  `valid_translations_shape?/1`, adds an error; otherwise returns the
  changeset untouched. Shared by every staff schema so the shape
  contract lives in one place.
  """
  @spec validate_translations(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  def validate_translations(changeset) do
    case Ecto.Changeset.get_change(changeset, :translations) do
      nil ->
        changeset

      val ->
        if valid_translations_shape?(val) do
          changeset
        else
          Ecto.Changeset.add_error(
            changeset,
            :translations,
            Gettext.Macros.gettext_with_backend(
              PhoenixKitStaff.Gettext,
              "is not a valid translations map"
            )
          )
        end
    end
  end

  @doc """
  Reads a translatable `field` (a DB-column name string) off `record`
  in the requested `lang`, with primary-fallback semantics: a missing
  or empty (`""`) language override returns the primary-column value.
  `lang` may be `nil` (multilang disabled), in which case the primary
  column is returned directly. Shared by every staff schema's
  `localized_<field>/2` helpers.
  """
  @spec localized_field(struct(), String.t(), String.t() | nil) :: String.t() | nil
  def localized_field(record, field, lang) do
    primary = Map.get(record, String.to_existing_atom(field))

    case lookup_translation(Map.get(record, :translations), lang, field) do
      nil -> primary
      "" -> primary
      val -> val
    end
  end

  defp lookup_translation(translations, lang, field)
       when is_map(translations) and is_binary(lang) do
    case language_entry(translations, lang) do
      %{} = lang_map -> Map.get(lang_map, field)
      _ -> nil
    end
  end

  defp lookup_translation(_translations, _lang, _field), do: nil

  @doc "Short 3-letter month name, translated (`Jan`, `Feb`, ...)."
  @spec short_month(1..12) :: String.t()
  defdelegate short_month(month), to: PhoenixKit.Utils.Date
end
