defmodule CaseManagerWeb.LiveMap.MapComponent do
  use CaseManagerWeb, :live_component
  alias CaseManagerWeb.LiveMap.MapButtons

  defp main_layers do
    [
      %{
        layer: "aircraft",
        icon: "mdi-airplane",
        title: "Aircrafts: Shown"
      },
      %{
        layer: "ship",
        icon: "mdi-ship-wheel",
        title: "Ships: Shown"
      }
    ]
  end

  defp base_layers do
    [
      %{
        layer: "oilAndGasPlatforms",
        icon: "mdi-tower-fire",
        title: "Oil & Gas Platforms"
      },
      %{
        layer: "sarAndMilitary",
        icon: "mdi-alert",
        title: "SAR & Military Areas"
      },
      %{
        layer: "territorialWaters",
        icon: "mdi-waves",
        title: "Territorial Waters"
      }
    ]
  end

  attr :tracks, :list, default: []
  attr :case_positions, :list, default: []
  attr :width, :string, default: "w-full"
  attr :height, :string, default: "h-[300px]"
  attr :padding, :string, default: "p-20"
  attr :live_action, :atom, default: nil

  def full_map(assigns) do
    ~H"""
    <div class="relative flex flex-col flex-1">
      <div class="hidden">
        <a id="edit-marker-link" phx-push="patch" href=""></a>
      </div>
      <div class="fixed top-20 left-4 z-2 flex flex-col">
        <MapButtons.round_button
          id="add-marker-btn"
          action={:marker}
          current_live_action={@live_action}
          icon="mdi-map-marker-plus"
          title="Add marker"
          size="xl"
          inactive_class="bg-lime-600 hover:bg-lime-500 dark:bg-lime-700 dark:hover:bg-lime-600"
        />
        <MapButtons.round_button
          id="playback-toggle-btn"
          action={:playback}
          current_live_action={@live_action}
          icon="mdi-history"
          title="Toggle playback"
          class="mt-2"
          inactive_class="bg-gray-600 hover:bg-gray-500 dark:bg-gray-700 dark:hover:bg-gray-600"
        />
        <MapButtons.round_button
          id="settings-btn"
          action={:settings}
          current_live_action={@live_action}
          icon="mdi-cog"
          title="Settings"
          class="mt-2"
          inactive_class="bg-gray-600 hover:bg-gray-500 dark:bg-gray-700 dark:hover:bg-gray-600"
        />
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

      <div class="fixed bottom-4 left-4 bg-base-200 dark:bg-gray-800 p-2 rounded-box shadow-md z-10 flex flex-col gap-1">
        <%= for layer <- main_layers() do %>
          <MapButtons.menu_button
            id={"toggle-#{layer.layer}"}
            phx-hook=".LayerToggle"
            phx-value-layer={layer.layer}
            icon={layer.icon}
            title={layer.title}
          />
        <% end %>
      </div>

      <div
        id="right-side-menu"
        phx-update="ignore"
        class="fixed bottom-4 right-4 bg-base-200 dark:bg-gray-800 p-2 rounded-box shadow-md flex flex-col gap-1 z-10"
      >
        <div id="base-layers-menu" class="hidden flex flex-col gap-1 mb-1">
          <%= for layer <- base_layers() do %>
            <MapButtons.menu_button
              id={"toggle-#{layer.layer}"}
              phx-hook=".LayerToggle"
              phx-value-layer={layer.layer}
              icon={layer.icon}
              title={layer.title}
            />
          <% end %>
        </div>
        <div id="import-export-menu" class="hidden flex flex-col gap-1 mb-1">
          <MapButtons.menu_button
            id="import-btn"
            phx-click={CaseManagerWeb.LiveMap.EventBus.dispatch("markers:import")}
            icon="mdi-file-import"
            title="Import Markers"
          />
          <MapButtons.menu_button
            id="import-fpl-btn"
            phx-click={CaseManagerWeb.LiveMap.EventBus.dispatch("fpl:import")}
            icon="mdi-file-import"
            title="Import FPL"
          />
          <MapButtons.menu_button
            id="export-btn"
            phx-click={CaseManagerWeb.LiveMap.EventBus.dispatch("markers:export")}
            icon="mdi-file-export"
            title="Export Markers"
          />
          <MapButtons.menu_button
            id="remove-all-markers-btn"
            phx-click={CaseManagerWeb.LiveMap.EventBus.dispatch("markers:remove_all")}
            icon="mdi-delete-sweep"
            title="Remove all markers"
          />
          <MapButtons.menu_button
            id="clear-fpl-btn"
            class="hidden"
            phx-click={CaseManagerWeb.LiveMap.EventBus.dispatch("fpl:clear")}
            icon="mdi-delete"
            title="Clear FPL"
          />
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
        class="fixed bottom-2 left-1/2 transform -translate-x-1/2 w-2/3 bg-white/80 p-2 rounded text-sm shadow dark:bg-gray-800/80 dark:text-white flex items-center gap-4 z-20 hidden"
        phx-hook="WindowTool"
        data-tool-id="playback"
      >
        <button
          id="play-pause-btn"
          class="w-8 h-8 flex items-center justify-center text-lg rounded-full hover:bg-gray-200 dark:hover:bg-gray-700"
          title="Play/Pause"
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
      <CaseManagerWeb.LiveMap.CoordinatesDisplay.render_coordinates assigns={assigns} />
    </div>

    <script :type={Phoenix.LiveView.ColocatedHook} name=".LayerToggle">
      import { eventBus } from "@/js/event_bus.js";
      import { settingsProvider, AIRCRAFTS, SHIPS } from "@/js/settings_provider.js";
      import { VESSEL_LAYER_STATES } from "@/js/constants.js";
      import { toggleVesselTypeLayers, toggleBackgroundLayer } from "@/js/map_layer_manager.js";

      export default {
        mounted() {
          this.layer = this.el.getAttribute("phx-value-layer");
          this.isVesselToggle = ["aircraft", "ship"].includes(this.layer);

          this.el.addEventListener("click", (e) => {
            e.preventDefault();
            e.stopPropagation();

            if (this.isVesselToggle) {
              toggleVesselTypeLayers(this.layer, this.el);
            } else {
              toggleBackgroundLayer(this.layer, this.el);
            }
          });

          if (this.isVesselToggle) {
            this.updateVesselToggleLabel();
            eventBus.on("settings:updated", () => this.updateVesselToggleLabel());
          }
        },

        updateVesselToggleLabel() {
          const isAircraft = this.layer === "aircraft";
          const categoryKey = isAircraft ? AIRCRAFTS : SHIPS;
          const settings = settingsProvider.get();
          const categorySettings = settings.visibility[categoryKey];

          const subSettings = Object.values(categorySettings);
          const allPointsVisible = subSettings.every((s) => s.point);
          const allTracksVisible = subSettings.every((s) => s.track);
          const noPointsVisible = subSettings.every((s) => !s.point);

          let state;
          if (allPointsVisible && allTracksVisible) {
            state = 0; // Shown
          } else if (allPointsVisible && !allTracksVisible) {
            const someTracksVisible = subSettings.some((s) => s.track);
            state = someTracksVisible ? 3 : 1; // Custom or Latest only
          } else if (noPointsVisible) {
            state = 2; // Hidden
          } else {
            state = 3; // Custom
          }

          const layerName = this.layer.charAt(0).toUpperCase() + this.layer.slice(1);
          this.el.querySelector("span:last-child").textContent =
            `${layerName}s: ${VESSEL_LAYER_STATES[state]}`;
        }
      }
    </script>
    """
  end
end
