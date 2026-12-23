defmodule CaseManagerWeb.LiveMap.Show do
  @moduledoc """
  The Live Map view.

  ## State Management

  The Live Map employs a **client-centric** state management model to ensure a responsive
  UI that can function even in offline or high-latency scenarios.

  - **Single Source of Truth:** A JavaScript `ToolStateManager` singleton
    (`assets/js/tool_state_manager.js`) is the definitive source of truth for
    which tool window (e.g., marker editor, settings) is currently active.

  - **State Changes:** All actions that open or close a tool window (e.g., button clicks,
    popup actions) call the `window.toolStateManager.setActiveTool(toolId, payload)` function.
    This function updates the client's state, changes the URL using `history.pushState`,
    and dispatches a `tool:state_changed` event on the client-side `eventBus`.

  - **UI Updates:** All components, including LiveView hooks and standard JS components,
    listen for the `tool:state_changed` event and update their visibility and internal
    state accordingly. This ensures only one tool is visible at a time.

  - **Server Synchronization:**
    - On initial page load, `mount` and `handle_params` determine the active tool from
      the URL and push a `set_initial_tool` event to the client to synchronize its state.
    - For tools that require server-side data, the client
      state manager pushes an `activate_tool` event to the LiveView, which then
      assigns the necessary data (e.g., form changesets) for rendering.

  ## Offline use

  The browser keeps every track it receives in IndexedDB (`assets/js/position_store.js`),
  and `priv/static/service-worker.js` caches this page and its assets. Once the map is
  loaded, and after every reconnect, the client sends `request_full_tracks`. The
  `full_tracks_snapshot` reply is merged into the browser's copy. Without a connection,
  the page is served from the cache and shows the stored tracks on a map style that needs
  no network. A small indicator at the top of the map shows how fresh that data is.
  """
  use CaseManagerWeb, :live_view
  require Logger
  alias CaseManager.Plugins

  @impl true
  def mount(_params, _session, socket) do
    Logger.info("[#{DateTime.utc_now()}] Starting mount")

    socket =
      socket
      |> assign(
        case_positions: get_case_positions(),
        map_tools: Plugins.available_map_tools(),
        page_title: "Live Map",
        show_all_tracks: true,
        visible_grids: MapSet.new()
      )

    if connected?(socket) do
      # Subscribe to live position updates
      Phoenix.PubSub.subscribe(CaseManager.PubSub, "live_positions")
      # Subscribe to case updates
      Phoenix.PubSub.subscribe(CaseManager.PubSub, "cases")
    end

    {:ok, socket}
  end

  @impl true
  def handle_params(_params, _url, socket) do
    live_action =
      if plugin_action?(socket.assigns.live_action) and
           not Enum.any?(socket.assigns.map_tools, &(&1.action == socket.assigns.live_action)) do
        :show
      else
        socket.assigns.live_action
      end

    socket = assign(socket, live_action: live_action)

    # On every patch, re-sync the client's tool state with the server's live_action.
    # This handles browser back/forward navigation that triggers a patch.
    if connected?(socket) do
      tool =
        case socket.assigns.live_action do
          :marker -> "marker"
          :settings -> "settings"
          :playback -> "playback"
          action -> tool_id_for_action(socket.assigns.map_tools, action)
        end

      push_event(socket, "set_initial_tool", %{tool: tool, payload: %{}})
    else
      socket
    end
    |> then(&{:noreply, &1})
  end

  @impl true
  # This event will be emitted through PubSub by LivePositionsService
  def handle_info({:track_update, track}, socket) do
    if track_visible?(track, socket.assigns.visible_grids) do
      socket =
        socket
        |> push_event("track_update", %{
          track: track
        })

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  # This event will be emitted through PubSub by LivePositionsService
  def handle_info({:position_update, position}, socket) do
    if position_visible?(position, socket.assigns.visible_grids) do
      {:noreply, push_event(socket, "position_update", position)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:positions_update, positions}, socket) do
    visible_positions =
      Enum.filter(positions, &position_visible?(&1, socket.assigns.visible_grids))

    if visible_positions != [] do
      {:noreply, push_event(socket, "positions_update", %{positions: visible_positions})}
    else
      {:noreply, socket}
    end
  end

  @impl true
  # This event will be emitted through PubSub by Cases.ex
  def handle_info({:case_updated, case}, socket) do
    Logger.debug("Received case update for #{case.id}")
    handle_case_change(socket, case)
    {:noreply, push_event(socket, "case_update", %{case_positions: get_case_positions()})}
  end

  @impl true
  # This event will be emitted through PubSub by Cases.ex
  def handle_info({:case_created, case}, socket) do
    Logger.debug("Received new case #{case.id}")
    handle_case_change(socket, case)
  end

  @impl true
  def handle_info({:start_map_tool, id, params}, socket) do
    case Enum.find(socket.assigns.map_tools, &(&1.id == id)) do
      nil -> {:noreply, socket}
      tool -> {:noreply, start_async(socket, {:map_tool, id}, fn -> tool.module.run(params) end)}
    end
  end

  defp handle_case_change(socket, case) do
    # This is only a quick prefilter to check if its worth to reload the case list
    seven_days_ago = DateTime.utc_now() |> DateTime.add(-7 * 24 * 60 * 60)

    if DateTime.compare(case.occurred_at, seven_days_ago) == :gt do
      {:noreply, push_event(socket, "case_update", %{case_positions: get_case_positions()})}
    else
      {:noreply, socket}
    end
  end

  @impl true
  # The client asks for every track once its map is ready and after each reconnect,
  # and replaces the browser's offline cache with the current snapshot.
  def handle_event("request_full_tracks", _params, socket) do
    tracks =
      case CaseManager.LivePositionsService.get_all_tracks_snapshot() do
        {:ok, tracks} ->
          Logger.info(
            "[#{DateTime.utc_now()}] Tracks loaded from LivePositionsService: #{length(tracks)} tracks"
          )

          tracks

        {:error, _reason} ->
          nil
      end

    {:noreply, push_event(socket, "full_tracks_snapshot", %{tracks: tracks})}
  end

  @impl true
  def handle_event("set_visible_grids", %{"grids" => grids}, socket) do
    {:noreply, assign(socket, visible_grids: MapSet.new(grids))}
  end

  @impl true
  def handle_event("request_track", %{"id" => id}, socket) when not is_nil(id) do
    case CaseManager.LivePositionsService.get_track_by_id(id) do
      nil ->
        {:noreply, socket}

      track ->
        {:noreply, push_event(socket, "track_update", %{track: track})}
    end
  end

  def handle_event("request_track", _, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("request_tracks", %{"grids" => grids}, socket) do
    tracks = CaseManager.LivePositionsService.get_tracks_in_grids(grids)
    {:noreply, socket |> push_event("load_tracks", %{tracks: tracks})}
  end

  def handle_event("request_tracks", _, socket) do
    data = %{
      tracks: CaseManager.LivePositionsService.get_all_tracks()
    }

    {:noreply, socket |> push_event("load_tracks", data)}
  end

  @impl true
  def handle_event("activate_tool", %{"tool" => id}, socket) do
    case Enum.find(socket.assigns.map_tools, &(&1.id == id)) do
      nil -> {:noreply, socket}
      tool -> {:noreply, assign(socket, live_action: tool.action)}
    end
  end

  @impl true
  def handle_async({:map_tool, id}, {:ok, {:ok, geojson}}, socket) do
    {:noreply,
     socket
     |> push_event("map_tool_data", %{id: id, geojson: geojson})
     |> put_flash(:info, "Map tool result is ready!")}
  end

  @impl true
  def handle_async({:map_tool, _id}, {:ok, {:error, error}}, socket) do
    {:noreply,
     socket
     |> put_flash(:error, map_tool_error_message(error))}
  end

  @impl true
  def handle_async({:map_tool, _id}, {:exit, _error}, socket) do
    {:noreply,
     socket
     |> put_flash(:error, "Map tool failed")}
  end

  defp map_tool_error_message(%{"detail" => detail}) when is_binary(detail),
    do: map_tool_error_message(detail)

  defp map_tool_error_message(error) when is_binary(error), do: "Map tool failed. " <> error
  defp map_tool_error_message(_error), do: "Map tool failed"

  defp plugin_action?(action), do: Enum.any?(Plugins.map_tools(), &(&1.action == action))

  defp tool_id_for_action(tools, action) do
    case Enum.find(tools, &(&1.action == action)) do
      nil -> nil
      tool -> tool.id
    end
  end

  defp get_case_positions do
    try do
      CaseManager.Cases.list_current_cases()
      |> CaseManager.Repo.preload(:positions)
      |> Enum.map(&CaseManager.GeoTools.prepare_case_for_livemap/1)
      |> Enum.filter(&(&1.positions != []))
    rescue
      e ->
        Logger.error("Failed to get case positions: #{inspect(e)}")
        []
    end
  end

  defp track_visible?(track, visible_grids) do
    case track.positions do
      [[_ts, lat, lon | _] | _] ->
        grid_key = CaseManager.LivePositionsService.get_grid_key(lat, lon)
        MapSet.member?(visible_grids, grid_key)

      _ ->
        false
    end
  end

  defp position_visible?(%{grid: grid}, visible_grids) do
    MapSet.member?(visible_grids, grid)
  end

  defp position_visible?(_, _), do: true
end
