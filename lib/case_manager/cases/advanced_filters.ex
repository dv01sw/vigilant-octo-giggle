defmodule CaseManager.Cases.AdvancedFilters do
  import Ecto.Query

  defmacro resolved_sar_zone(case_sar_zone, place_sar_zone) do
    quote do
      fragment("COALESCE(?, ?)", unquote(case_sar_zone), unquote(place_sar_zone))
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
end
