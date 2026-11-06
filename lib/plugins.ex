defmodule CaseManager.Plugins do
  @moduledoc "Compile-time discovery and integration of bundled plugins."

  @plugin_dir Path.join(__DIR__, "plugins")
  @external_resource @plugin_dir
  @plugin_files Path.wildcard(Path.join([@plugin_dir, "*", "plugin.ex"]))
  @plugins Enum.map(@plugin_files, fn path ->
             path
             |> Path.dirname()
             |> Path.basename()
             |> Macro.camelize()
             |> then(&Module.concat([CaseManager, Plugins, &1]))
           end)

  def modules, do: @plugins

  def router_override(modules \\ @plugins) do
    case router_provider(modules) do
      nil -> nil
      module -> module.router_override()
    end
  end

  def error_renderer(modules \\ @plugins) do
    case router_provider(modules) do
      nil ->
        nil

      module ->
        if function_exported?(module, :error_renderer, 0), do: module.error_renderer(), else: nil
    end
  end

  defp router_provider(modules) do
    providers =
      modules
      |> registry()
      |> Map.values()
      |> Enum.filter(&function_exported?(&1, :router_override, 0))

    case providers do
      [] -> nil
      [provider] -> provider
      _ -> raise ArgumentError, "multiple plugin router overrides"
    end
  end

  def event_types(modules \\ @plugins) do
    modules
    |> registry()
    |> Map.values()
    |> Enum.flat_map(fn module ->
      if function_exported?(module, :event_types, 0), do: module.event_types(), else: []
    end)
  end

  def datasources(modules \\ @plugins) do
    modules
    |> registry()
    |> Map.values()
    |> Enum.flat_map(fn module ->
      if function_exported?(module, :datasources, 0), do: module.datasources(), else: []
    end)
    |> Enum.reduce(%{}, fn %{module: module, placement: placement}, acc ->
      unless placement in [:service, :worker] do
        raise ArgumentError, "unsupported datasource placement: #{inspect(placement)}"
      end

      if Map.has_key?(acc, module) do
        raise ArgumentError, "duplicate plugin datasource: #{inspect(module)}"
      end

      Map.put(acc, module, placement)
    end)
  end

  def validate_datasource_configs!(services, workers, modules \\ @plugins) do
    declarations = datasources(modules)

    for {placement, configs} <- [service: services, worker: workers], spec <- configs do
      module =
        case spec do
          {module, _opts} -> module
          module -> module
        end

      case Map.get(declarations, module) do
        nil ->
          :ok

        ^placement ->
          :ok

        declared ->
          raise ArgumentError,
                "plugin datasource #{inspect(module)} belongs in #{inspect(declared)} configs"
      end
    end

    :ok
  end

  def registry(modules \\ @plugins) do
    Enum.reduce(modules, %{}, fn module, registry ->
      Code.ensure_compiled!(module)
      id = module.id()

      if Map.has_key?(registry, id) do
        raise ArgumentError, "duplicate plugin id: #{inspect(id)}"
      end

      Map.put(registry, id, module)
    end)
  end

  def module_for(id) do
    Map.get(registry(), id)
  end

  def can_view?(id, user) do
    case module_for(id) do
      nil -> false
      module -> module.permission_grants(user) != []
    end
  end

  def live_routes(auth, modules \\ @plugins) do
    routes =
      modules
      |> registry()
      |> Map.values()
      |> Enum.flat_map(& &1.live_routes())

    Enum.each(routes, fn route ->
      unless route.auth in [:docs, :admin, :regular, :authenticated] do
        raise ArgumentError, "unsupported plugin route authorization: #{inspect(route.auth)}"
      end
    end)

    paths = Enum.map(routes, & &1.path)

    if length(paths) != length(Enum.uniq(paths)) do
      raise ArgumentError, "duplicate plugin route"
    end

    Enum.filter(routes, &(&1.auth == auth))
  end

  defmacro install_live_routes(auth) do
    auth = Macro.expand(auth, __CALLER__)

    routes = CaseManager.Plugins.live_routes(auth)

    expressions =
      Enum.map(routes, fn %{path: path, view: view, action: action} ->
        quote do
          live(unquote(path), unquote(view), unquote(action))
        end
      end)

    quote do
      (unquote_splicing(expressions))
    end
  end

  defmacro install_live_routes(auth, plugin_module) do
    auth = Macro.expand(auth, __CALLER__)
    plugin_module = Macro.expand(plugin_module, __CALLER__)

    plugin_modules =
      if is_atom(plugin_module) and
           not String.starts_with?(Atom.to_string(plugin_module), "Elixir.") do
        case CaseManager.Plugins.module_for(plugin_module) do
          nil -> []
          module -> [module]
        end
      else
        [plugin_module]
      end

    expressions =
      CaseManager.Plugins.live_routes(auth, plugin_modules)
      |> Enum.map(fn %{path: path, view: view, action: action} ->
        quote do
          live(unquote(path), unquote(view), unquote(action))
        end
      end)

    quote do
      (unquote_splicing(expressions))
    end
  end

  def controller_routes(auth, modules \\ @plugins) do
    routes =
      modules
      |> registry()
      |> Map.values()
      |> Enum.flat_map(fn module ->
        if function_exported?(module, :controller_routes, 0),
          do: module.controller_routes(),
          else: []
      end)

    Enum.each(routes, fn route ->
      unless route.auth in [:regular_reduced] do
        raise ArgumentError,
              "unsupported plugin controller route authorization: #{inspect(route.auth)}"
      end
    end)

    keys = Enum.map(routes, &{&1.method, &1.path})

    if length(keys) != length(Enum.uniq(keys)) do
      raise ArgumentError, "duplicate plugin controller route"
    end

    Enum.filter(routes, &(&1.auth == auth))
  end

  defmacro install_controller_routes(auth) do
    auth = Macro.expand(auth, __CALLER__)

    expressions =
      Enum.map(CaseManager.Plugins.controller_routes(auth), fn %{
                                                                 method: method,
                                                                 path: path,
                                                                 controller: controller,
                                                                 action: action
                                                               } ->
        quote do
          match(unquote(method), unquote(path), unquote(controller), unquote(action))
        end
      end)

    quote do
      (unquote_splicing(expressions))
    end
  end

  def nav_items(user, variant) do
    registry()
    |> Map.values()
    |> Enum.flat_map(& &1.nav_items(user, variant))
  end

  def permission_grants(user) do
    registry()
    |> Map.values()
    |> Enum.flat_map(& &1.permission_grants(user))
  end

  def background_map_layers(modules \\ @plugins) do
    layers =
      modules
      |> registry()
      |> Map.values()
      |> Enum.flat_map(fn module ->
        if function_exported?(module, :background_map_layers, 0),
          do: module.background_map_layers(),
          else: []
      end)

    ids = Enum.map(layers, & &1.id)
    sources = Enum.map(layers, & &1.source)
    style_ids = Enum.flat_map(layers, fn layer -> Enum.map(layer.layers_light, & &1.id) end)

    mismatched_themes =
      Enum.any?(layers, fn layer ->
        Enum.sort(Enum.map(layer.layers_light, & &1.id)) !=
          Enum.sort(Enum.map(layer.layers_dark, & &1.id))
      end)

    if length(ids) != length(Enum.uniq(ids)) or
         length(sources) != length(Enum.uniq(sources)) or
         length(style_ids) != length(Enum.uniq(style_ids)) or
         mismatched_themes or
         Enum.any?(
           sources,
           &(&1 in [
               "oilAndGasPlatforms",
               "sarZone",
               "tunisiaMilArea",
               "territorialWaters",
               "positions",
               "all-tracks",
               "cases",
               "fpl-track"
             ])
         ) or
         Enum.any?(
           style_ids,
           &(&1 in ["oilAndGasPlatforms", "sarZone", "tunisiaMilArea", "territorialWaters"])
         ) or
         Enum.any?(ids, &(&1 in ["oilAndGasPlatforms", "sarAndMilitary", "territorialWaters"])) do
      raise ArgumentError, "conflicting plugin background map layers"
    end

    layers
  end

  def map_tools(modules \\ @plugins) do
    tools =
      modules
      |> registry()
      |> Map.values()
      |> Enum.flat_map(fn module ->
        if function_exported?(module, :map_tools, 0), do: module.map_tools(), else: []
      end)

    ids = Enum.map(tools, & &1.id)

    if length(ids) != length(Enum.uniq(ids)) do
      raise ArgumentError, "duplicate map tool id"
    end

    if Enum.any?(ids, &(&1 in ["marker", "settings", "playback"])) do
      raise ArgumentError, "map tool id conflicts with a core tool"
    end

    tools
  end

  def available_map_tools do
    Enum.filter(map_tools(), & &1.module.available?())
  end

  def available_map_tool(id) when is_binary(id) do
    Enum.find(available_map_tools(), &(&1.id == id))
  end

  def reporting_cutoff(modules \\ @plugins) do
    providers =
      modules
      |> registry()
      |> Map.values()
      |> Enum.filter(&function_exported?(&1, :reporting_cutoff, 0))

    case providers do
      [] -> :unavailable
      [provider] -> {:ok, provider.reporting_cutoff()}
      _ -> raise ArgumentError, "multiple plugin reporting cutoff providers"
    end
  end

  def live_positions_policy(modules \\ @plugins) do
    providers =
      modules
      |> registry()
      |> Map.values()
      |> Enum.filter(&function_exported?(&1, :live_positions_policy, 0))

    case providers do
      [] -> nil
      [provider] -> provider.live_positions_policy()
      _ -> raise ArgumentError, "multiple plugin live positions policies"
    end
  end
end
