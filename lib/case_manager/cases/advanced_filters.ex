defmodule CaseManager.Cases.AdvancedFilters do
  import Ecto.Query

  defmacro resolved_sar_zone(case_sar_zone, place_sar_zone) do
    quote do
      fragment("COALESCE(?, ?)", unquote(case_sar_zone), unquote(place_sar_zone))
    end
  end

  defmacro resolved_departure_country(case_country, place_country) do
    quote do
      fragment("COALESCE(?, ?)", unquote(place_country), unquote(case_country))
    end
  end

  @doc """
  Turns a timestamp or other date like field into a date, so that the source field can then be filtered by date without a time component.
  """
  def date_filter(query, %Flop.Filter{value: value, op: op}, opts) do
    source = Keyword.fetch!(opts, :source)

    expr =
      dynamic(
        [r],
        fragment("(?)::date", field(r, ^source))
      )

    conditions =
      case op do
        :>= -> dynamic([r], ^expr >= ^value)
        :<= -> dynamic([r], ^expr <= ^value)
      end

    where(query, ^conditions)
  end

  @doc """
  Turns a timestamp or other date like field into a month, so that the source field can then be filtered with month resolution.
  """
  def month_filter(query, %Flop.Filter{value: value, op: op}, opts) do
    source = Keyword.fetch!(opts, :source)

    expr =
      dynamic(
        [r],
        fragment("to_char(?, 'YYYY-MM')", field(r, ^source))
      )

    conditions =
      case op do
        :>= -> dynamic([r], ^expr >= ^value)
        :<= -> dynamic([r], ^expr <= ^value)
      end

    where(query, ^conditions)
  end

  @doc """
  Filters by the resolved SAR zone, preferring the case value over the departure place value.
  """
  def sar_zone_filter(query, %Flop.Filter{value: value, op: :==}, _opts)
      when value in ["unknown", :unknown] do
    where(
      query,
      [c, place: p],
      is_nil(resolved_sar_zone(c.sar_zone, p.sar_zone))
    )
  end

  def sar_zone_filter(query, %Flop.Filter{value: value, op: :==}, _opts) do
    where(
      query,
      [c, place: p],
      resolved_sar_zone(c.sar_zone, p.sar_zone) == ^to_string(value)
    )
  end

  @doc """
  Filters by departure country, preferring the case field over the departure place.
  """
  def departure_country_filter(query, %Flop.Filter{value: value, op: :==}, _opts)
      when value in ["unknown", :unknown] do
    where(
      query,
      [c, place: p],
      is_nil(resolved_departure_country(c.departure_country, p.country)) or
        fragment("lower(?)", resolved_departure_country(c.departure_country, p.country)) ==
          "unknown"
    )
  end

  def departure_country_filter(query, %Flop.Filter{value: value, op: :==}, _opts) do
    country = value |> to_string() |> String.downcase()

    where(
      query,
      [c, place: p],
      fragment("lower(?)", resolved_departure_country(c.departure_country, p.country)) ==
        ^country
    )
  end

  @doc """
  Filters cases where any selected actor name appears as an exact token in the generated
  comma-separated actor involvement column.
  """
  def actors_involved_generated_names_filter(
        query,
        %Flop.Filter{value: actor_names, op: :in},
        _opts
      ) do
    actor_names =
      actor_names
      |> List.wrap()
      |> Enum.reject(&is_nil/1)

    if actor_names == [] do
      query
    else
      where(
        query,
        [c],
        fragment(
          "string_to_array(COALESCE(?, ''), ', ') && ?",
          c.actors_involved_generated,
          ^actor_names
        )
      )
    end
  end

  @doc """
  Filters cases where any selected actor is associated through `actors_outcome`.
  """
  def actors_outcome_names_filter(
        query,
        %Flop.Filter{value: actor_names, op: :in},
        _opts
      ) do
    actor_names = actor_names |> List.wrap() |> Enum.reject(&is_nil/1)

    if actor_names == [] do
      query
    else
      where(
        query,
        [c],
        fragment(
          """
          EXISTS (
            SELECT 1
            FROM cases_actors_outcome AS case_actor
            JOIN actors AS actor ON actor.id = case_actor.actor_id
            WHERE case_actor.case_id = ?
              AND actor.name = ANY(?::text[])
          )
          """,
          c.id,
          ^actor_names
        )
      )
    end
  end
end
