defmodule CaseManagerWeb.LiveMapLive do
  use CaseManagerWeb, :live_view
  require Logger

  attr :tracks, :list, default: []
  attr :case_positions, :list, default: []
  attr :width, :string, default: "w-full"
  attr :height, :string, default: "h-[300px]"
  attr :padding, :string, default: "p-20"

  def full_map(assigns) do
    ~H"""
    <div class="relative flex flex-col flex-1">
      <!-- Layer controls -->
      <div class="fixed top-20 left-4 z-2 flex flex-col">
        <button
          phx-update="ignore"
          id="add-marker-btn"
          phx-click={JS.dispatch("eventbus", to: "body", detail: %{type: "marker:open"})}
          class="btn btn-circle  btn-xl bg-lime-600 text-white text-2xl hover:bg-lime-500 dark:bg-lime-700 dark:hover:bg-lime-600 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2"
        >
          <span class="mdi mdi-map-marker-plus"></span>
          <span class="sr-only">Add marker</span>
        </button>
        <button
          phx-update="ignore"
          id="playback-toggle-btn"
          phx-click={JS.dispatch("eventbus", to: "body", detail: %{type: "playback:toggle"})}
          class="btn btn-circle btn-lg mt-2 bg-gray-600 text-white text-xl hover:bg-gray-500 dark:bg-gray-700 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2"
        >
          <span class="mdi mdi-history"></span>
          <span class="sr-only">Toggle playback</span>
        </button>
        <button
          id="settings-btn"
          class="btn btn-circle btn-lg mt-2 bg-gray-600 text-white text-xl hover:bg-gray-500 dark:bg-gray-700 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2"
          phx-click={JS.toggle(to: "#settings-window-container")}
        >
          <span class="mdi mdi-cog"></span>
          <span class="sr-only">Settings</span>
        </button>
      </div>
      <div
        id="case-map"
        class={"map flex-1 #{@width} #{@height} #{@padding}"}
        phx-hook="Mapbox"
        phx-update="ignore"
        data-token={Application.get_env(:case_manager, :map_box_token, "")}
        data-case-positions={JSON.encode!(@case_positions)}
      >
      </div>

      <.focus_wrap
        id="settings-window-container"
        class="hidden fixed top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 bg-white p-4 rounded-lg shadow-lg z-50 dark:bg-gray-800 dark:text-white w-[400px]"
        phx-update="ignore"
        tabindex="-1"
      >
        <settings-window></settings-window>
      </.focus_wrap>

      <div
        id="place-marker-window"
        class="hidden fixed top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 bg-white p-4 rounded-lg shadow-lg z-50 dark:bg-gray-800 dark:text-white w-96"
        phx-update="ignore"
      >
        <h3 id="marker-window-title" class="text-lg font-bold mb-4">Place Marker</h3>
        <form id="place-marker-form">
          <input type="hidden" id="marker-edit-index" />
          <div class="mb-3">
            <label for="marker-name" class="block text-sm font-medium">Name</label>
            <input
              type="text"
              id="marker-name"
              class="mt-1 w-full p-1 border rounded dark:bg-gray-700 dark:border-gray-600"
            />
          </div>
          <div class="mb-3">
            <label for="marker-coords" class="block text-sm font-medium">Coordinates</label>
            <input
              type="text"
              id="marker-coords"
              class="mt-1 w-full p-1 border rounded dark:bg-gray-700 dark:border-gray-600"
              placeholder="e.g. 35.123, 12.456"
            />
            <parser-results id="parser-suggestions"></parser-results>
          </div>
          <div class="mb-4">
            <label class="block text-sm font-medium">Color</label>
            <color-picker id="marker-color-picker" for="marker-color"></color-picker>
            <input type="hidden" id="marker-color" value="#FF0000" />
          </div>
          <div class="flex justify-end gap-2">
            <button
              type="button"
              id="cancel-place-marker"
              class="px-4 py-2 rounded bg-gray-200 hover:bg-gray-300 dark:bg-gray-600 dark:hover:bg-gray-500 text-sm"
            >
              Cancel
            </button>
            <button
              id="marker-form-submit-btn"
              type="submit"
              class="px-4 py-2 rounded bg-blue-500 text-white hover:bg-blue-600 dark:bg-blue-600 dark:hover:bg-blue-700 text-sm"
            >
              Place Marker
            </button>
          </div>
        </form>
      </div>

      <div class="fixed bottom-4 left-4 bg-base-200 dark:bg-gray-800 p-2 rounded-box shadow-md z-10 flex flex-col gap-1">
        <button
          id="toggle-aircraft"
          phx-hook="LayerToggle"
          phx-value-layer="aircraft"
          class="btn w-full justify-start bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
        >
          <span class="mdi-airplane"></span>
          <span>Aircrafts: Shown</span>
        </button>
        <button
          id="toggle-ship"
          phx-hook="LayerToggle"
          phx-value-layer="ship"
          class="btn w-full justify-start bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
        >
          <span class="mdi-ship-wheel"></span>
          <span>Ships: Shown</span>
        </button>
      </div>

      <div
        id="right-side-menu"
        phx-update="ignore"
        class="fixed bottom-4 right-4 bg-base-200 dark:bg-gray-800 p-2 rounded-box shadow-md flex flex-col gap-1 z-10"
      >
        <div id="base-layers-menu" class="hidden flex flex-col gap-1 mb-1">
          <button
            id="toggle-oil-gas"
            phx-hook="LayerToggle"
            phx-value-layer="oilAndGasPlatforms"
            class="btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
          >
            <span class="mdi-tower-fire"></span>
            <span>Oil & Gas Platforms</span>
          </button>
          <button
            id="toggle-sar-military"
            phx-hook="LayerToggle"
            phx-value-layer="sarAndMilitary"
            class="btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
          >
            <span class="mdi-alert"></span>
            <span>SAR & Military Areas</span>
          </button>
          <button
            id="toggle-waters"
            phx-hook="LayerToggle"
            phx-value-layer="territorialWaters"
            class="btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
          >
            <span class="mdi-waves"></span>
            <span>Territorial Waters</span>
          </button>
          <button
            id="toggle-hard-limits"
            phx-hook="LayerToggle"
            phx-value-layer="hardLimits"
            class="btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
          >
            <span class="mdi-cancel"></span>
            <span>Hard Limits</span>
          </button>
          <button
            id="toggle-grid"
            phx-hook="LayerToggle"
            phx-value-layer="grid"
            class="btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
          >
            <span class="mdi-grid"></span>
            <span>Green Grid</span>
          </button>
        </div>
        <div id="import-export-menu" class="hidden flex flex-col gap-1 mb-1">
          <button
            id="import-btn"
            phx-click={JS.dispatch("eventbus", to: "body", detail: %{type: "markers:import"})}
            class="btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
          >
            <span class="mdi-file-import"></span>
            <span>Import Markers</span>
          </button>
          <button
            id="import-fpl-btn"
            phx-click={JS.dispatch("eventbus", to: "body", detail: %{type: "fpl:import"})}
            class="btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
          >
            <span class="mdi-file-import"></span>
            <span>Import FPL</span>
          </button>
          <button
            id="export-btn"
            phx-click={JS.dispatch("eventbus", to: "body", detail: %{type: "markers:export"})}
            class="btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
          >
            <span class="mdi-file-export"></span>
            <span>Export Markers</span>
          </button>
          <button
            id="remove-all-markers-btn"
            phx-click={JS.dispatch("eventbus", to: "body", detail: %{type: "markers:remove_all"})}
            class="btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
          >
            <span class="mdi mdi-delete-sweep"></span>
            <span>Remove all markers</span>
          </button>
          <button
            id="clear-fpl-btn"
            phx-click={JS.dispatch("eventbus", to: "body", detail: %{type: "fpl:clear"})}
            class="hidden btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
          >
            <span class="mdi mdi-delete"></span>
            <span>Clear FPL</span>
          </button>
        </div>
        <button
          id="import-export-btn"
          phx-click={
            JS.toggle_class("hidden", to: "#import-export-menu")
            |> JS.add_class("hidden", to: "#base-layers-menu")
          }
          class="btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
        >
          <span class="mdi-swap-vertical"></span>
          <span>Import/Export</span>
        </button>
        <button
          id="base-layers-btn"
          phx-click={
            JS.toggle_class("hidden", to: "#base-layers-menu")
            |> JS.add_class("hidden", to: "#import-export-menu")
          }
          class="btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3"
        >
          <span class="mdi-layers"></span>
          <span>Base Layers</span>
        </button>
      </div>
      <div
        id="playback-container"
        class="hidden fixed bottom-2 left-1/2 transform -translate-x-1/2 w-2/3 bg-white/80 p-2 rounded text-sm shadow dark:bg-gray-800/80 dark:text-white flex items-center gap-4 z-20"
        phx-update="ignore"
      >
        <button
          id="play-pause-btn"
          class="w-8 h-8 flex items-center justify-center text-lg rounded-full hover:bg-gray-200 dark:hover:bg-gray-700"
        >
          <span class="mdi mdi-play"></span>
          <span class="sr-only">Play/Pause</span>
        </button>
        <div class="flex-grow flex flex-col items-center">
          <input
            type="range"
            id="time-slider"
            class="w-full h-2 bg-gray-200 rounded-lg appearance-none cursor-pointer dark:bg-gray-700"
          />
          <div id="current-time-display" class="text-center text-xs mt-1 tabular-nums"></div>
        </div>
      </div>
      <div
        id="coordinates-display"
        class="fixed bottom-2 left-1/2 transform -translate-x-1/2 bg-white/80 px-3 py-1 rounded text-sm shadow dark:bg-gray-800/80 dark:text-white"
      >
        <span id="coordinates-text">0, 0</span>
      </div>
    </div>
    """
  end

  @impl true
  def mount(_params, _session, socket) do
    Logger.info("[#{DateTime.utc_now()}] Starting mount")
    case_positions = get_case_positions()

    socket =
      socket
      |> assign(
        case_positions: case_positions,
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
    socket =
      socket
      |> push_event("load_tracks", %{
        tracks: CaseManager.LivePositionsService.get_all_tracks()
      })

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

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.fullscreen flash={@flash}>
      <.full_map width="w-full" height="h-full" padding="p-0" case_positions={@case_positions} />
    </Layouts.fullscreen>
    """
  end
end
