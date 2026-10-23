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
  """
  use CaseManagerWeb, :live_view
  import CaseManagerWeb.LiveMap.MapComponent
  require Logger

  @impl true
  def mount(_params, _session, socket) do
    Logger.info("[#{DateTime.utc_now()}] Starting mount")

    socket =
      socket
      |> assign(
        case_positions: get_case_positions(),
        page_title: "Live Map",
        show_all_tracks: true
      )

    if connected?(socket) do
      # Subscribe to live position updates
      Phoenix.PubSub.subscribe(CaseManager.PubSub, "live_positions")
      # Subscribe to case updates
      Phoenix.PubSub.subscribe(CaseManager.PubSub, "cases")
      send(self(), :push_initial_data)
    end

    {:ok, socket}
  end

  @impl true
  def handle_params(_params, _url, socket) do
    # On every patch, re-sync the client's tool state with the server's live_action.
    # This handles browser back/forward navigation that triggers a patch.
    if connected?(socket) do
      tool =
        case socket.assigns.live_action do
          :marker -> "marker"
          :settings -> "settings"
          :playback -> "playback"
          _ -> nil
        end

      push_event(socket, "set_initial_tool", %{tool: tool, payload: %{}})
    else
      socket
    end
    |> then(&{:noreply, &1})
  end

  @impl true
  def handle_info(:push_initial_data, socket) do
    tracks = CaseManager.LivePositionsService.get_all_tracks()

    Logger.info(
      "[#{DateTime.utc_now()}] Tracks loaded from LivePositionsService: #{length(tracks)} tracks"
    )

    socket =
      socket
      |> push_event("load_tracks", %{
        tracks: tracks
      })

    {:noreply, socket}
  end

  @impl true
  # This event will be emitted through PubSub by LivePositionsService
  def handle_info({:track_update, track}, socket) do
    # Logger.debug("Received track update for #{track.id}")

    socket =
      socket
      |> push_event("track_update", %{
        track: track
      })

    {:noreply, socket}
  end

  @impl true
  # This event will be emitted through PubSub by LivePositionsService
  def handle_info({:position_update, position}, socket) do
    {:noreply, push_event(socket, "position_update", position)}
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
  def handle_event("request_tracks", _, socket) do
    data = %{
      tracks: CaseManager.LivePositionsService.get_all_tracks()
    }

    {:noreply, socket |> push_event("load_tracks", data)}
  end

  def handle_event("activate_tool", %{"tool" => _tool}, socket) do
    # For other tools that might be server-backed in the future.
    {:noreply, socket}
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
end
