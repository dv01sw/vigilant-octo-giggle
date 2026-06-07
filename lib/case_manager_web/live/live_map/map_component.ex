defmodule CaseManagerWeb.LiveMap.MapComponent do
  use CaseManagerWeb, :live_component
  alias CaseManagerWeb.LiveMap.MapButtons
  alias CaseManagerWeb.LiveMap.EventBus

  defp main_layers do
    [
      %{
        layer: "aircraft",
        icon: "mdi-airplane",
        title: "Aircraft: Shown"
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
        title: "Territorial Sea (12 NM)"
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
      <div
        id="tracks-loading-indicator"
        phx-update="ignore"
        class="pointer-events-none absolute top-1/2 left-1/2 z-20 flex -translate-x-1/2 -translate-y-1/2 items-center gap-2 rounded-full border border-sky-200 bg-white/95 px-3 py-1.5 text-sm font-medium text-slate-700 shadow-lg shadow-slate-900/10 transition duration-200 dark:border-sky-900/60 dark:bg-slate-950/90 dark:text-slate-100"
        aria-live="polite"
      >
        <.icon name="hero-arrow-path" class="size-4 animate-spin text-sky-600 dark:text-sky-400" />
        <span>Loading tracks...</span>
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
            phx-click={EventBus.dispatch("markers:import")}
            icon="mdi-file-import"
            title="Import Markers"
          />
          <MapButtons.menu_button
            id="import-fpl-btn"
            phx-click={EventBus.dispatch("fpl:import")}
            icon="mdi-file-import"
            title="Import FPL"
          />
          <MapButtons.menu_button
            id="export-btn"
            phx-click={EventBus.dispatch("markers:export")}
            icon="mdi-file-export"
            title="Export Markers"
          />
          <MapButtons.menu_button
            id="remove-all-markers-btn"
            phx-click={EventBus.dispatch("markers:remove_all")}
            icon="mdi-delete-sweep"
            title="Remove all markers"
          />
          <MapButtons.menu_button
            id="clear-fpl-btn"
            class="hidden"
            phx-click={EventBus.dispatch("fpl:clear")}
            icon="mdi-delete"
            title="Clear FPL"
          />
        </div>
        <MapButtons.menu_button
          id="import-export-btn"
          phx-click={
            JS.toggle_class("hidden", to: "#import-export-menu")
            |> JS.add_class("hidden", to: "#base-layers-menu")
          }
          icon="mdi-swap-vertical"
          title="Import/Export"
        />
        <MapButtons.menu_button
          id="base-layers-btn"
          phx-click={
            JS.toggle_class("hidden", to: "#base-layers-menu")
            |> JS.add_class("hidden", to: "#import-export-menu")
          }
          icon="mdi-layers"
          title="Base Layers"
        />
      </div>
      <CaseManagerWeb.LiveMap.PlaybackComponent.render_playback assigns={assigns} />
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

          const layerName = this.layer === "aircraft" ? "Aircraft" : "Ships";
          this.el.querySelector("span:last-child").textContent =
            `${layerName}: ${VESSEL_LAYER_STATES[state]}`;
        }
      }
    </script>
    """
  end
end
