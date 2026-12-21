defmodule CaseManagerWeb.FlopFilterTools do
  require Logger

  @doc """
  Applies Flop filters to the given query and stores the meta in the process dictionary.
  """
  def apply_flop_filters(query, %{params: params, resource_module: resource_module}) do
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
    Logger.warning("No resource_module provided for apply_flop_filters")
    apply_flop_filters(query, %{params: params, resource_module: nil})
  end

  def flop_opts(nil), do: []

  def flop_opts(resource_module) do
    if Code.ensure_loaded?(resource_module) and
         function_exported?(resource_module, :__flop_schema__, 0) do
      [for: resource_module]
    else
      []
    end
  end
end
