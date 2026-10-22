defmodule CaseManagerWeb.LiveMap.Show do
  @moduledoc """
  The Live Map view.

  ## Component Presentation Patterns

  There are two main ways components are presented in the Live Map:

  1. **Server-Side Rendered and Triggered (SSR-Triggered):**
     Components are rendered conditionally based on `@live_action`.
     The server controls the visibility and lifecycle of these components.

  2. **Server-Side Rendered and JS-Activated (SSR-JS):**
     Components like `SettingsWindowComponent` and `MarkerWindowComponent` are
     always rendered as hidden by the server but managed on the client side via JavaScript.
     This approach provides lower latency and better "offline" responsiveness for
     UI elements that don't strictly require server round-trips for every interaction.

  ## Communication

  All communication between the map and its overlay components should flow through
  the client-side `eventBus` (see `assets/js/event_bus.js`). This decoupled pattern
  allows components (both JS and LiveView Hooks) to interact without direct dependencies.

  ### Common Event Types:
  - `window:open`: Opens a specific window (e.g., `%{id: "marker", action: "edit", index: 0}`)
  - `window:close`: Closes a specific window
  - `marker:add_temporary`: Places a new temporary marker on the map
  - `marker:edit`: Triggers the edit flow for a specific marker
  - `marker:update`: Updates an existing marker's data
  - `marker:remove`: Removes a specific marker
  - `marker:get_data`: Requests data for a specific marker (typically used by the edit window)
  - `playback:started` / `playback:stopped`: Notifies that history replay state changed
  - `settings:changed`: Broadcasts updates to user preferences
  - `notification:show` / `notification:hide`: Manages the display of UI notifications
  """
  use CaseManagerWeb, :live_view
  import CaseManagerWeb.LiveMap.MapComponent
  require Logger

  @impl true
  def mount(_params, _session, socket) do
    Logger.info("[#{DateTime.utc_now()}] Starting mount")
    case_positions = get_case_positions()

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
