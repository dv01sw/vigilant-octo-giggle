import mapboxgl from "mapbox-gl";
import {
  addBackgroundLayers,
  addVesselLayers,
  addCaseLayers,
  addDepartureCountLayers,
  addCaseRouteDensityLayers,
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
import { installMapExtensions } from "./map_extensions.js";
import { MapInteractionManager } from "./map_interaction_manager.js";
import { addMarkerImages } from "./map_marker_images.js";
import {
  offlineStyle,
  isOfflineStyle,
  withoutText,
  addOfflineShipLabelImage,
} from "./offline_map.js";

const lightStyle = "mapbox://styles/docsaibo/cmbunee06016101sc8rd97n9v/";
const darkStyle = "mapbox://styles/docsaibo/cmgj2vexx003101qz9swt5c6n/";
const remoteStyle = (isDark) => (isDark ? darkStyle : lightStyle);

export const Mapbox = {
  mounted() {
    this.mapTools = new Set(JSON.parse(this.el.dataset.mapTools || "[]"));
    // Only the full live map keeps tracks in the browser and works offline.
    this.offlineCapable = this.mapTools.has("live_tracks");
    if (this.offlineCapable && !this.isOfflineBootstrap) {
      window.mapHookMounted = true;
      if (window.offlineMapHook) {
        Mapbox.destroyed.call(window.offlineMapHook);
        window.offlineMapHook = null;
      }
      window.positionStore?.setConnected(true);
    }
    window.eventBus = eventBus;
    window.settingsProvider = settingsProvider;
    initializeTimezone();

    const self = this;
    const el = this.el;
    this.fplManager = null;
    this.hasTool = (tool) => this.mapTools.has(tool);
    this.backgroundMapLayers = JSON.parse(el.dataset.backgroundMapLayers || "[]");
    settingsProvider.registerBackgroundLayers(this.backgroundMapLayers);
    this.mapExtensions = JSON.parse(el.dataset.mapExtensions || "[]");
    toolStateManager.registerPluginTools(this.mapExtensions);
    this.tracksLoadingIndicator = el.parentElement.querySelector(
      '[data-map-role="tracks-loading-indicator"]',
    );

    this.setTracksLoading = (isLoading) => {
      if (!this.tracksLoadingIndicator) return;

      this.tracksLoadingIndicator.classList.toggle("hidden", !isLoading);
    };

    // Initialize Managers (without map if not supported)
    this.dataManager = null;
    this.interactionManager = null;

    this.socketReady = !this.isOfflineBootstrap;
    this.pushIfConnected = (name, payload) => {
      if (!this.socketReady || !this.liveSocket?.isConnected()) return;
      this.pushEvent(name, payload)?.catch?.(() => {});
    };

    // Sync state with server on initial load
    this.handleEvent("set_initial_tool", ({ tool, payload }) => {
      toolStateManager.setActiveTool(
        tool,
        payload,
        "server",
        self.pushIfConnected,
      );
    });

    this.loadedGrids = new Set();

    if (this.hasTool("live_tracks")) {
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

        // Cull track data for non-visible grids. Offline, culled tracks could
        // not be requested again, so everything cached stays.
        if (this.dataManager && this.socketReady) {
          this.cullTracks(currentGrids);
        }

        // Notify server of currently visible grids for server-side filtering
        self.pushIfConnected("set_visible_grids", { grids: Array.from(currentGrids) });

        if (newGrids.length > 0) {
          newGrids.forEach((gridStr) => this.loadedGrids.add(gridStr));
          self.pushIfConnected("request_tracks", { grids: newGrids });
        }
      };
      eventBus.on("data:tracks_requested", this.onTracksRequested);

      this.onTrackRequested = (event) => {
        const { id } = event.detail;
        self.pushIfConnected("request_track", { id });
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

    // The live map starts with the offline style, which needs no network, and
    // switches to the detailed Mapbox style once the socket is connected.
    this.map = new mapboxgl.Map({
      container: el,
      style: this.offlineCapable ? offlineStyle(isDark) : remoteStyle(isDark),
      language: ["en-US", "en"],
      center: [15, 35],
      zoom: 6,
      failIfMajorPerformanceCaveat: false,
    });
    if (this.hasTool("navigation")) {
      this.map.addControl(new mapboxgl.NavigationControl());
    }
    this.map.getCanvas().style.cursor = "crosshair";

    if (this.offlineCapable) {
      // The offline style has no glyphs: drop text from every symbol layer
      // added while it is shown (vessels, cases, plugins, FPL).
      const addLayer = this.map.addLayer.bind(this.map);
      this.map.addLayer = (layer, beforeId) =>
        addLayer(isOfflineStyle(this.map) ? withoutText(layer) : layer, beforeId);
      this.onStyleImageMissing = ({ id }) => addOfflineShipLabelImage(this.map, id);
      this.map.on("styleimagemissing", this.onStyleImageMissing);
    }

    if (this.hasTool("live_tracks")) {
      this.map.on("load", () => {
        this.onTracksRequested();
      });

      this.map.on("moveend", () => {
        this.onTracksRequested();
      });
    }

    this.dataManager = new MapDataManager(
      this,
      this.map,
      this.offlineCapable ? window.positionStore : null,
    );
    this.setTracksLoading(this.hasTool("live_tracks"));
    if (!this.socketReady) {
      this.dataManager.ready.then(() => this.setTracksLoading(false));
    }
    this.interactionManager = new MapInteractionManager(
      this,
      this.map,
      this.dataManager,
    );

    this.onThemeChange = () => {
      const isDark = getThemeIsDark();
      if (this.offlineCapable && !this.socketReady) {
        this.map.setStyle(offlineStyle(isDark), { diff: false });
        return;
      }

      const currentStyle = this.map.getStyle().name;
      const targetStyleName = isDark ? "Mapbox Dark" : "Mapbox Light";

      if (currentStyle !== targetStyleName) {
        this.useRemoteStyle();
      }
    };
    window.addEventListener("phx:set-theme", this.onThemeChange);

    this.map.on("style.load", () => {
      console.log("MAP LOADED");
      const isDark = getThemeIsDark();
      const offline = isOfflineStyle(this.map);
      if (!offline) this.remoteStylePending = false;
      // Mapbox sprites are not available offline; draw the vessel icons instead.
      if (offline) addMarkerImages(this.map, isDark);

      if (this.hasTool("fpl") && !this.fplManager) {
        this.fplManager = new FPLManager(this.map);
      }

      if (this.hasTool("background_layers")) {
        addBackgroundLayers(this.map, isDark, this.backgroundMapLayers);
      }

      if (this.hasTool("vessel_layers")) {
        addVesselLayers(this.map, isDark, offline);
      }

      if (this.hasTool("case_layers")) {
        const caseFeatures = casePositionsToFeatures(
          this.dataManager.casePositions,
        );
        addCaseLayers(this.map, caseFeatures, isDark);
      }

      if (this.hasTool("case_route_density_layers")) {
        addCaseRouteDensityLayers(
          this.map,
          this.dataManager.caseRouteDensity,
          isDark,
        );
      }

      if (this.hasTool("departure_count_layers")) {
        addDepartureCountLayers(
          this.map,
          this.dataManager.departureCounts,
          isDark,
        );
      }

      installMapExtensions(
        this.map,
        this.mapExtensions,
        isDark,
        this.dataManager.mapToolData,
      );

      if (this.fplManager) {
        this.fplManager.initialize(isDark);
      }

      if (this.hasTool("live_tracks")) {
        if (this.dataManager.pendingTracks) {
          this.dataManager.updateTrackSources();
          this.dataManager.pendingTracks = null;
        } else {
          this.dataManager.updateTrackSources();
        }
      }

      if (this.hasTool("case_layers")) {
        this.dataManager.updateCases();
      }

      if (this.hasTool("case_route_density_layers")) {
        this.dataManager.updateCaseRouteDensity();
      }

      if (this.hasTool("departure_count_layers")) {
        this.dataManager.updateDepartureCounts();
      }

      if (this.hasTool("fit_cases")) {
        this.interactionManager.fitBoundsToCases();
      }
    });

    if (this.offlineCapable) {
      this.map.on("error", (event) => {
        if (!this.remoteStylePending) return;
        console.warn("Detailed map unavailable; using offline style", event.error);
        this.remoteStylePending = false;
        this.map.setStyle(offlineStyle(getThemeIsDark()), { diff: false });
      });

      if (this.socketReady) {
        this.map.once("load", () => {
          this.requestFullSync();
          this.useRemoteStyle();
        });
      }
    }

    this.dataManager.syncInitialData(el.dataset);
  },

  useRemoteStyle() {
    if (!this.map) return;
    this.remoteStylePending = true;
    this.map.setStyle(remoteStyle(getThemeIsDark()), { diff: false });
  },

  requestFullSync() {
    window.positionStore?.beginSync();
    this.pushIfConnected("request_full_tracks", {});
  },

  disconnected() {
    if (!this.offlineCapable) return;
    this.socketReady = false;
    window.positionStore?.setConnected(false);
    this.dataManager
      ?.loadCachedTracks()
      .then(() => this.setTracksLoading(false));
    if (this.map && !isOfflineStyle(this.map)) {
      this.remoteStylePending = false;
      this.map.setStyle(offlineStyle(getThemeIsDark()), { diff: false });
    }
  },

  reconnected() {
    if (!this.offlineCapable) return;
    this.socketReady = true;
    window.positionStore?.setConnected(true);
    this.loadedGrids.clear();
    this.requestFullSync();
    if (this.map) {
      this.onTracksRequested?.();
      if (isOfflineStyle(this.map)) this.useRemoteStyle();
    }
  },

  updated() {
    if (this.dataManager) {
      this.dataManager.syncInitialData(this.el.dataset);
    }
  },

  destroyed() {
    if (this.offlineCapable && !this.isOfflineBootstrap) window.mapHookMounted = false;
    if (this.dataManager) this.dataManager.destroy();
    if (this.interactionManager) this.interactionManager.destroy();
    if (this.onTracksRequested)
      eventBus.off("data:tracks_requested", this.onTracksRequested);
    if (this.onTrackRequested)
      eventBus.off("data:track_requested", this.onTrackRequested);
    if (this.onThemeChange)
      window.removeEventListener("phx:set-theme", this.onThemeChange);
    if (this.map && this.onStyleImageMissing)
      this.map.off("styleimagemissing", this.onStyleImageMissing);
    if (this.map) this.map.remove();

    window.eventBus = null;
    window.settingsProvider = null;
  },
};
