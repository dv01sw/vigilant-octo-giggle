import mapboxgl from "mapbox-gl";
import {
  addBackgroundLayers,
  addVesselLayers,
  addCaseLayers,
  casePositionsToFeatures,
  calculateVisibleGrids,
} from "./map_layer_manager.js";
import "./marker_window.js";
import { eventBus } from "./event_bus.js";
import { toolStateManager } from "./tool_state_manager.js";
import { settingsProvider } from "./settings_provider.js";
import { initializeTimezone } from "./timezone.js";
import { getThemeIsDark } from "./theme.js";
import { FPLManager } from "./fpl_manager.js";
import { MapDataManager } from "./map_data_manager.js";
import { MapInteractionManager } from "./map_interaction_manager.js";

export const Mapbox = {
  mounted() {
    window.eventBus = eventBus;
    window.settingsProvider = settingsProvider;
    initializeTimezone();

    const self = this;
    const el = this.el;
    this.fplManager = null;
    this.isEmbeddedMap = el.classList.contains("embedded");
    this.tracksLoadingIndicator = el.parentElement.querySelector(
      "#tracks-loading-indicator",
    );

    this.setTracksLoading = (isLoading) => {
      if (!this.tracksLoadingIndicator) return;

      this.tracksLoadingIndicator.classList.toggle("hidden", !isLoading);
    };

    // Initialize Managers (without map if not supported)
    this.dataManager = null;
    this.interactionManager = null;

    // Sync state with server on initial load
    this.handleEvent("set_initial_tool", ({ tool, payload }) => {
      toolStateManager.setActiveTool(
        tool,
        payload,
        "server",
        self.pushEvent.bind(self),
      );
    });

    this.loadedGrids = new Set();

    if (!this.isEmbeddedMap) {
      this.onTracksRequested = () => {
        const bounds = self.map.getBounds();
        const { newGrids, currentGrids } = calculateVisibleGrids(
          bounds,
          this.loadedGrids,
        );

        // Evict grids that are no longer visible
        this.loadedGrids.forEach((gridKey) => {
          if (!currentGrids.has(gridKey)) {
            this.loadedGrids.delete(gridKey);
          }
        });

        // Cull track data for non-visible grids
        if (this.dataManager) {
          this.cullTracks(currentGrids);
        }

        // Notify server of currently visible grids for server-side filtering
        self.pushEvent("set_visible_grids", { grids: Array.from(currentGrids) });

        if (newGrids.length > 0) {
          newGrids.forEach((gridStr) => this.loadedGrids.add(gridStr));
          self.pushEvent("request_tracks", { grids: newGrids });
        }
      };
      eventBus.on("data:tracks_requested", this.onTracksRequested);

      this.onTrackRequested = (event) => {
        const { id } = event.detail;
        self.pushEvent("request_track", { id });
      };
      eventBus.on("data:track_requested", this.onTrackRequested);
    }

    if (!mapboxgl.supported()) {
      console.log(
        "Mapbox not supported (WebGL missing), skipping Mapbox initialization",
      );
      this.setTracksLoading(false);
      this.interactionManager = new MapInteractionManager(this, null, null);
      return;
    }

    mapboxgl.accessToken = el.dataset.token;
    const isDark = getThemeIsDark();
    const lightStyle = "mapbox://styles/docsaibo/cmbunee06016101sc8rd97n9v/";
    const darkStyle = "mapbox://styles/docsaibo/cmgj2vexx003101qz9swt5c6n/";

    this.map = new mapboxgl.Map({
      container: el,
      style: isDark ? darkStyle : lightStyle,
      language: ["en-US", "en"],
      center: [15, 35],
      zoom: 6,
      failIfMajorPerformanceCaveat: false,
    });
    this.map.addControl(new mapboxgl.NavigationControl());
    this.map.getCanvas().style.cursor = "crosshair";

    if (!this.isEmbeddedMap) {
      this.map.on("load", () => {
        this.onTracksRequested();
      });

      this.map.on("moveend", () => {
        this.onTracksRequested();
      });
    }

    this.dataManager = new MapDataManager(this, this.map);
    this.setTracksLoading(!this.isEmbeddedMap);
    this.interactionManager = new MapInteractionManager(
      this,
      this.map,
      this.dataManager,
    );

    this.onThemeChange = () => {
      const isDark = getThemeIsDark();
      const currentStyle = this.map.getStyle().name;
      const targetStyleName = isDark ? "Mapbox Dark" : "Mapbox Light";

      if (currentStyle !== targetStyleName) {
        this.map.setStyle(isDark ? darkStyle : lightStyle, { diff: false });
      }
    };
    window.addEventListener("phx:set-theme", this.onThemeChange);

    this.map.on("style.load", () => {
      console.log("MAP LOADED");
      const isDark = getThemeIsDark();

      if (!this.fplManager) {
        this.fplManager = new FPLManager(this.map);
      }

      addBackgroundLayers(this.map, isDark);
      if (!this.isEmbeddedMap) {
        addVesselLayers(this.map, isDark);
      }

      const caseFeatures = casePositionsToFeatures(
        this.dataManager.casePositions,
      );
      addCaseLayers(this.map, caseFeatures, isDark);
      this.fplManager.initialize(isDark);

      if (!this.isEmbeddedMap) {
        if (this.dataManager.pendingTracks) {
          this.dataManager.updateTrackSources();
          this.dataManager.pendingTracks = null;
        } else {
          this.dataManager.updateTrackSources();
        }
      }

      this.dataManager.updateCases();
      this.interactionManager.fitBoundsToCases();
    });

    this.dataManager.syncInitialData(el.dataset);
  },

  destroyed() {
    if (this.dataManager) this.dataManager.destroy();
    if (this.interactionManager) this.interactionManager.destroy();
    if (this.onTracksRequested)
      eventBus.off("data:tracks_requested", this.onTracksRequested);
    if (this.onTrackRequested)
      eventBus.off("data:track_requested", this.onTrackRequested);
    if (this.onThemeChange)
      window.removeEventListener("phx:set-theme", this.onThemeChange);
    if (this.map) this.map.remove();

    window.eventBus = null;
    window.settingsProvider = null;
  },
};
