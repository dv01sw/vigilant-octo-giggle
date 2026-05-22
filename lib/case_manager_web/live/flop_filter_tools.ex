defmodule CaseManagerWeb.FlopFilterTools do
  import Ecto.Query

  def date_to_datetime(params) do
    case get_in(params, ["filters"]) do
      nil -> params
      filters -> Map.put(params, "filters", process_filters(filters))
    end
  end

  def apply_flop_filters(query, %{params: params, resource_module: resource_module}) do
    # Allow Date only filters to filter DateTime fields
    params = date_to_datetime(params)
    {params, sar_zone} = extract_sar_zone_filter(params)
    flop_opts = flop_opts(resource_module)

    # TODO: find a better implementation for sar_zone filters, which need to be applied to joined tables
    # and filtering for case.sar_zone and place.sar_zone.
    case Flop.validate(params, flop_opts) do
      {:ok, flop} ->
        query =
          query
          |> maybe_join_departure_place(sar_zone)
          |> apply_sar_zone_filter(sar_zone)

        meta = Flop.meta(query, flop, flop_opts)

        Process.put(:flop_meta, meta)

        Flop.query(query, flop, flop_opts)

      {:error, meta} ->
        # Store error meta and return base query so Permit doesn't crash Repo.all()
        Process.put(:flop_meta, meta)
        query
    end
  end

  def apply_flop_filters(query, params) do
    apply_flop_filters(query, %{params: params, resource_module: nil})
  end

  def process_filters(filters) do
    Enum.map(filters, &process_filter/1)
    |> Enum.into(%{})
  end

  def process_filter({key, filter}) do
    if filter["field"] == "occurred_at" && filter["value"] != "" do
      {key, append_time_if_missing(filter)}
    else
      {key, filter}
    end
  end

  def append_time_if_missing(filter_map) do
    filter_string = filter_map["value"]

    if Regex.match?(~r/\d\d:\d\d:\d\d/, filter_string) do
      filter_map
    else
      Map.put(filter_map, "value", filter_string <> get_time_for_op(filter_map["op"]))
    end
  end

  def get_time_for_op(op) do
    case op do
      ">=" -> "T00:00:00"
      "<=" -> "T23:59:59"
      _ -> ""
    end
  end

  defp flop_opts(nil), do: []

  defp flop_opts(resource_module) do
    if Flop.Schema.impl_for(struct(resource_module)) != Flop.Schema.Any do
      [for: resource_module]
    else
      []
    end
  end

  def datetime_to_date(filter) do
    case filter do
      %{field: :occurred_at, value: value} when not is_nil(value) ->
        %{filter | value: value |> datetime_to_datestring()}

      filter ->
        filter
    end
  end

  defp datetime_to_datestring(value) when is_binary(value) do
    value |> String.split("T") |> hd()
  end

  defp datetime_to_datestring(value) when is_struct(value, DateTime) do
    value |> DateTime.to_iso8601() |> datetime_to_datestring()
  end

  defp datetime_to_datestring(value) do
    value
  end

  defp maybe_join_departure_place(query, nil), do: query
  defp maybe_join_departure_place(query, ""), do: query

  defp maybe_join_departure_place(query, _sar_zone) do
    has_join? =
      Enum.any?(query.joins, fn join ->
        join.as == :departure_place
      end)

    if has_join? do
      query
    else
      from c in query,
        left_join: p in assoc(c, :departure_place),
        as: :departure_place
    end
  end

  defp extract_sar_zone_filter(params) do
    filters = Map.get(params, "filters", %{})

    {sar_zone_filters, remaining_filters} =
      Enum.split_with(filters, fn {_key, filter} ->
        filter["field"] == "sar_zone"
      end)

    sar_zone =
      case sar_zone_filters do
        [{_, filter}] ->
          filter["value"]

        _ ->
          nil
      end

    updated_params =
      Map.put(
        params,
        "filters",
        Enum.into(remaining_filters, %{})
      )

    {updated_params, sar_zone}
  end

  defp apply_sar_zone_filter(query, nil), do: query
  defp apply_sar_zone_filter(query, ""), do: query

  defp apply_sar_zone_filter(query, sar_zone) do
    from [c, departure_place: p] in query,
      where:
        c.sar_zone == ^sar_zone or
          p.sar_zone == ^sar_zone
  end
end
