defmodule CaseManagerWeb.LiveMap.MapComponent do
  use CaseManagerWeb, :live_component
  alias CaseManagerWeb.LiveMap.MapButtons
  alias CaseManagerWeb.LiveMap.EventBus

  @full_tools [
    :background_layers,
    :vessel_layers,
    :case_layers,
    :fpl,
    :live_tracks,
    :case_popups,
    :navigation,
    :marker_tools,
    :track_inspection,
    :playback,
    :keyboard_shortcuts,
    :layer_toggles,
    :context_menu,
    :measurement
  ]

  @read_only_tools [
    :background_layers,
    :case_layers,
    :case_popups,
    :navigation,
    :fit_cases,
    :layer_toggles
  ]

  @preview_tools [
    :case_layers,
    :case_popups,
    :navigation,
    :fit_cases
  ]

  @full_controls [
    :primary_tools,
    :vessel_toggles,
    :background_toggles,
    :import_export,
    :playback,
    :coordinates,
    :tracks_loading
  ]

  @read_only_controls [:background_toggles]

  def full_tools, do: @full_tools
  def read_only_tools, do: @read_only_tools
  def preview_tools, do: @preview_tools
  def full_controls, do: @full_controls
  def read_only_controls, do: @read_only_controls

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
  attr :map_tools, :list, default: []
  attr :id, :string, default: "case-map"
  attr :tools, :list, default: @preview_tools
  attr :controls, :list, default: []
  attr :render_empty, :boolean, default: true
  attr :zoom_to_cases, :boolean, default: true
  attr :map_class, :string, default: "embedded"
  attr :control_position, :string, default: "absolute"
  attr :map_token, :string, default: nil

  def map(assigns) do
    token = assigns.map_token || Application.get_env(:case_manager, :map_box_token, "")
    assigns = assign(assigns, :map_token, token)

    if is_binary(token) && String.trim(token) != "" do
      render_map(assigns)
    else
      render_missing_map(assigns)
    end
  end

  defp render_missing_map(assigns) do
    ~H"""
    <div
      :if={@render_empty || !Enum.empty?(@case_positions)}
      class={"relative flex flex-col flex-1 #{@width} #{@height}"}
    >
      <div
        id={@id}
        class={"flex flex-1 items-center justify-center rounded-lg border border-base-300 bg-base-200 text-sm text-base-content/70 #{@width} #{@height}"}
      >
        API Key missing
      </div>
    </div>
    """
  end

  defp render_map(assigns) do
    assigns =
      assigns
      |> assign(:encoded_tools, encode_atoms(assigns.tools))
      |> assign(
        :encoded_map_extensions,
        JSON.encode!(
          Enum.map(assigns.map_tools, fn tool ->
            %{
              id: tool.id,
              path: tool.path,
              source: tool.source,
              layers_light: tool.module.layers(false),
              layers_dark: tool.module.layers(true)
            }
          end)
        )
      )
      |> assign(:background_map_layers, CaseManager.Plugins.background_map_layers())
      |> assign(
        :encoded_background_map_layers,
        JSON.encode!(CaseManager.Plugins.background_map_layers())
      )
      |> assign(:encoded_zoom_to_cases, to_string(assigns.zoom_to_cases))
      |> assign(:show_primary_tools?, enabled?(assigns.controls, :primary_tools))
      |> assign(:show_vessel_toggles?, enabled?(assigns.controls, :vessel_toggles))
      |> assign(:show_background_toggles?, enabled?(assigns.controls, :background_toggles))
      |> assign(:show_import_export?, enabled?(assigns.controls, :import_export))
      |> assign(:show_playback?, enabled?(assigns.controls, :playback))
      |> assign(:show_coordinates?, enabled?(assigns.controls, :coordinates))
      |> assign(:show_tracks_loading?, enabled?(assigns.controls, :tracks_loading))
      |> assign(:show_marker_tools?, enabled?(assigns.tools, :marker_tools))
      |> assign(:left_controls_class, left_controls_class(assigns.control_position))
      |> assign(:bottom_left_controls_class, bottom_left_controls_class(assigns.control_position))
      |> assign(
        :bottom_right_controls_class,
        bottom_right_controls_class(assigns.control_position)
      )

    ~H"""
    <div
      :if={@render_empty || !Enum.empty?(@case_positions)}
      class={"relative flex flex-col flex-1 #{@width} #{@height}"}
    >
      <div :if={@show_marker_tools?} class="hidden">
        <a id="edit-marker-link" phx-push="patch" href=""></a>
      </div>
      <div
        :if={@show_tracks_loading?}
        id="tracks-loading-indicator"
        phx-update="ignore"
        class="pointer-events-none absolute top-1/2 left-1/2 z-20 flex -translate-x-1/2 -translate-y-1/2 items-center gap-2 rounded-full border border-sky-200 bg-white/95 px-3 py-1.5 text-sm font-medium text-slate-700 shadow-lg shadow-slate-900/10 transition duration-200 dark:border-sky-900/60 dark:bg-slate-950/90 dark:text-slate-100"
        aria-live="polite"
      >
        <.icon name="hero-arrow-path" class="size-4 animate-spin text-sky-600 dark:text-sky-400" />
        <span>Loading tracks...</span>
      </div>
      <div :if={@show_primary_tools?} class={@left_controls_class}>
        <MapButtons.round_button
          :if={@show_marker_tools?}
          id="add-marker-btn"
          action={:marker}
          current_live_action={@live_action}
          icon="mdi-map-marker-plus"
          title="Add marker"
          size="xl"
          inactive_class="bg-lime-600 hover:bg-lime-500 dark:bg-lime-700 dark:hover:bg-lime-600"
        />
        <MapButtons.round_button
          :if={@show_playback?}
          id="playback-toggle-btn"
          action={:playback}
          current_live_action={@live_action}
          icon="mdi-history"
          title="Toggle playback"
          class="mt-2"
          inactive_class="bg-gray-600 hover:bg-gray-500 dark:bg-gray-700 dark:hover:bg-gray-600"
        />
        <MapButtons.round_button
          :for={tool <- @map_tools}
          id={"map-tool-#{tool.id}-btn"}
          action={tool.action}
          current_live_action={@live_action}
          icon={tool.icon}
          title={tool.title}
          class="mt-2"
          inactive_class={tool.button_class}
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
        id={@id}
        class={"map flex-1 min-h-0 #{@map_class} #{@width} #{@height} #{@padding}"}
        phx-hook="Mapbox"
        phx-update="ignore"
        data-token={@map_token}
        data-case-positions={JSON.encode!(@case_positions)}
        data-map-tools={@encoded_tools}
        data-map-extensions={@encoded_map_extensions}
        data-background-map-layers={@encoded_background_map_layers}
        data-zoom-to-cases={@encoded_zoom_to_cases}
      >
      </div>

      <div :if={@show_vessel_toggles?} class={@bottom_left_controls_class}>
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
        :if={@show_background_toggles? || @show_import_export?}
        id="right-side-menu"
        phx-update="ignore"
        class={@bottom_right_controls_class}
      >
        <div id="base-layers-menu" class="hidden flex flex-col gap-1 mb-1">
          <%= for layer <- base_layers() ++ Enum.map(@background_map_layers, &%{layer: &1.id, icon: &1.icon, title: &1.title}) do %>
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
          :if={@show_import_export?}
          id="import-export-menu"
          class="hidden flex flex-col gap-1 mb-1"
        >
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
          :if={@show_import_export?}
          id="import-export-btn"
          phx-click={
            JS.toggle_class("hidden", to: "#import-export-menu")
            |> JS.add_class("hidden", to: "#base-layers-menu")
          }
          icon="mdi-swap-vertical"
          title="Import/Export"
        />
        <MapButtons.menu_button
          :if={@show_background_toggles?}
          id="base-layers-btn"
          phx-click={
            JS.toggle_class("hidden", to: "#base-layers-menu")
            |> JS.add_class("hidden", to: "#import-export-menu")
          }
          icon="mdi-layers"
          title="Base Layers"
        />
      </div>
      <CaseManagerWeb.LiveMap.PlaybackComponent.render_playback
        :if={@show_playback?}
        assigns={assigns}
      />
      <CaseManagerWeb.LiveMap.CoordinatesDisplay.render_coordinates
        :if={@show_coordinates?}
        assigns={assigns}
      />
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

  defp enabled?(controls, control), do: control in controls

  defp encode_atoms(values) do
    values
    |> Enum.map(&Atom.to_string/1)
    |> JSON.encode!()
  end

  defp left_controls_class("fixed"), do: "fixed top-20 left-4 z-2 flex flex-col"
  defp left_controls_class(_), do: "absolute top-4 left-4 z-10 flex flex-col"

  defp bottom_left_controls_class("fixed") do
    "fixed bottom-4 left-4 bg-base-200 dark:bg-gray-800 p-2 rounded-box shadow-md z-10 flex flex-col gap-1"
  end

  defp bottom_left_controls_class(_) do
    "absolute bottom-4 left-4 bg-base-200 dark:bg-gray-800 p-2 rounded-box shadow-md z-10 flex flex-col gap-1"
  end

  defp bottom_right_controls_class("fixed") do
    "fixed bottom-4 right-4 bg-base-200 dark:bg-gray-800 p-2 rounded-box shadow-md flex flex-col gap-1 z-10"
  end

  defp bottom_right_controls_class(_) do
    "absolute bottom-4 right-4 bg-base-200 dark:bg-gray-800 p-2 rounded-box shadow-md flex flex-col gap-1 z-10"
  end
end
