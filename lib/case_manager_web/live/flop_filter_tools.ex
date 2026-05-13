defmodule CaseManagerWeb.FlopFilterTools do
  def date_to_datetime(params) do
    case get_in(params, ["filters"]) do
      nil -> params
      filters -> Map.put(params, "filters", process_filters(filters))
    end
  end

  def apply_flop_filters(query, %{params: params, resource_module: resource_module}) do
    # Allow Date only filters to filter DateTime fields
    params = date_to_datetime(params)
    flop_opts = flop_opts(resource_module)

    case Flop.validate(params, flop_opts) do
      {:ok, flop} ->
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
end
