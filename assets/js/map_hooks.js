import mapboxgl from "mapbox-gl";
import { getPopupContent } from "./popup_templates.js";
import { NotificationTools } from "./notification_tools.js";
import { MeasurementTools } from "./measurement_tools.js";
import { ContextMenuTools } from "./context_menu_tools.js";
import {
  calculateHeading,
  formatLatLonDMS,
  calculateSpeed,
} from "./geospatial_calculations.js";
import {
  tracksToFeatures,
  latestPositionsToFeatures,
  casePositionsToFeatures,
  addBackgroundLayers,
  addVesselLayers,
  addCaseLayers,
  toggleVesselTypeLayers,
  toggleBackgroundLayer,
  initializeLayerTogglesUI,
} from "./map_layer_manager.js";
import { MarkerManager } from "./marker_manager.js";
import "./marker_window.js";
import { TrackInspection } from "./track_inspection_tools.js";
import { PlaybackManager } from "./playback_tools.js";
import { eventBus } from "./event_bus.js";
import { toolStateManager } from "./tool_state_manager.js";
import {
  settingsProvider,
  VISIBILITY,
  BACKGROUND,
  AIRCRAFTS,
  SHIPS,
} from "./settings_provider.js";
import { getThemeIsDark } from "./theme.js";
import { FPLManager } from "./fpl_manager.js";
import { VESSEL_LAYER_STATES } from "./constants.js";

/**
 * Reusable logic for tool windows to react to the centralized ToolStateManager.
 * Toggles the 'hidden' class and optionally calls a callback when opened.
 */
export const registerToolVisibility = (hook, toolId, onOpened) => {
  hook.toolId = toolId;
  hook.handleToolStateChange = ({ detail: { activeTool, payload } }) => {
    if (activeTool === toolId) {
      console.log(`[ToolVisibility:${toolId}] Opening tool`);
      hook.el.classList.remove("hidden");
      if (onOpened) onOpened(payload);
    } else {
      hook.el.classList.add("hidden");
    }
  };
  eventBus.on("tool:state_changed", hook.handleToolStateChange);

  // Instantly sync state on mount to prevent race conditions
  const currentTool = toolStateManager.getActiveTool();
  if (currentTool === toolId) {
    hook.el.classList.remove("hidden");
    if (onOpened) onOpened(toolStateManager.getActiveToolPayload());
  }
};

export const unregisterToolVisibility = (hook) => {
  if (hook.handleToolStateChange) {
    eventBus.off("tool:state_changed", hook.handleToolStateChange);
  }
};

export const WindowTool = {
  mounted() {
    const toolId = this.el.dataset.toolId;
    if (!toolId) {
      console.error(
        "WindowTool hook requires a data-tool-id attribute",
        this.el,
      );
      return;
    }
    registerToolVisibility(this, toolId);
  },
  destroyed() {
    unregisterToolVisibility(this);
  },
};

export const CoordinatesDisplay = {
  mounted() {
    this.handleMouseMove = (e) => {
      const { lngLat } = e.detail;
      const decimal = `${lngLat.lat.toFixed(4)}, ${lngLat.lng.toFixed(4)}`;
      const dms = formatLatLonDMS(lngLat.lat, lngLat.lng);
      this.el.textContent = `${dms} (${decimal})`;
    };
    eventBus.on("map:mousemove", this.handleMouseMove);
  },
  destroyed() {
    eventBus.off("map:mousemove", this.handleMouseMove);
  },
};

export const Mapbox = {
  mounted() {
    const self = this;
    let tracksData = {};
    const positionData = {
      tracks: tracksData,
      cases: [],
    };
    let isPlaybackActive = false;
    let mapInitialized = false;
    let fplManager = null;
    let currentMarkerManager = null;

    // Sync state with server on initial load
    this.handleEvent("set_initial_tool", ({ tool, payload }) => {
      if (tool) {
        toolStateManager.setActiveTool(
          tool,
          payload,
          "server",
          self.pushEvent.bind(self),
        );
      }
    });

    this.handlePositionUpdate = (payload) => {
      console.log("POSITION UPDATE:", payload.id);
      processPositionUpdate(payload, tracksData);
      if (!isPlaybackActive && mapInitialized)
        updateTrackSources(tracksData, map);

      // Notify other components (if any)
      eventBus.dispatch("data:position_updated", payload);
    };

    this.handleTrackUpdate = (payload) => {
      console.log(
        "TRACK UPDATE ARRIVED",
        payload.track.id,
        new Date().toISOString(),
      );
      processTrackUpdate(payload, tracksData);
      if (!isPlaybackActive && mapInitialized)
        updateTrackSources(tracksData, map);

      // Notify other components
      eventBus.dispatch("data:track_updated", payload);
    };

    this.handleTracksLoaded = ({ tracks }) => {
      console.log("POSITIONS ARRIVED", new Date().toISOString());
      // Store tracks for later use in popups
      tracksData = tracks.reduce((acc, track) => {
        acc[track.id] = track;
        return acc;
      }, {});
      positionData.tracks = tracksData;

      if (mapInitialized) {
        console.log("APPLYING NOW");
        updateTrackSources(tracksData, map);
      } else {
        pendingTracks = tracksData;
      }

      eventBus.dispatch("data:tracks_loaded", { tracks });
    };

    this.handleCasesUpdated = ({ case_positions }) => {
      console.log(
        "CASE UPDATE ARRIVED",
        case_positions.length,
        new Date().toISOString(),
      );
      casePositions = case_positions;
      positionData.cases = case_positions;
      if (mapInitialized) {
        updateCases(case_positions, map);
      }
      eventBus.dispatch("data:cases_updated", { case_positions });
    };

    // --- LiveView Event Handlers ---
    this.handleEvent("position_update", this.handlePositionUpdate);
    this.handleEvent("track_update", this.handleTrackUpdate);
    this.handleEvent("load_tracks", this.handleTracksLoaded);
    this.handleEvent("case_update", this.handleCasesUpdated);

    eventBus.on("data:tracks_requested", () => {
      self.pushEvent("request_tracks", {});
    });

    eventBus.on("map:playback_started", () => {
      isPlaybackActive = true;
    });

    function processPositionUpdate(payload, tracks) {
      const { id, timestamp, lat, lon, course } = payload;
      const track = tracks[id];
      if (track) {
        const last = track.positions[0];
        if (!(last && last[1] === lat && last[2] === lon)) {
          track.positions.unshift([timestamp, lat, lon, course || 0]);
        }
      } else {
        console.warn(
          `Received update for position without having a track: ${id}. Requesting full set from server.`,
        );
        eventBus.dispatch("data:tracks_requested", {});
      }
    }

    function processTrackUpdate(payload, tracks) {
      const { track } = payload;
      tracks[track.id] = track;
    }

    console.log("Mapbox mount");
    const el = this.el;
    mapboxgl.accessToken = el.dataset.token;

    let casePositions = el.dataset.casePositions
      ? JSON.parse(el.dataset.casePositions)
      : [];
    positionData.cases = casePositions;

    let zoomToCases = el.dataset.zoomToCases
      ? JSON.parse(el.dataset.zoomToCases)
      : false;

    let pendingTracks = null;
    const lightStyle = "mapbox://styles/docsaibo/cmbunee06016101sc8rd97n9v/";
    const darkStyle = "mapbox://styles/docsaibo/cmgj2vexx003101qz9swt5c6n/";

    const isDark = getThemeIsDark();

    const map = new mapboxgl.Map({
      container: el,
      style: isDark ? darkStyle : lightStyle,
      center: [15, 35],
      zoom: 6,
    });
    // Add zoom and rotation controls to the map.
    map.addControl(new mapboxgl.NavigationControl());

    map.getCanvas().style.cursor = "crosshair";

    setupUIInteractivity.call(this);

    window.addEventListener("phx:set-theme", (_e) => {
      const isDark = getThemeIsDark();
      const currentStyle = map.getStyle().name;
      const targetStyleName = isDark ? "Mapbox Dark" : "Mapbox Light";

      if (map && currentStyle !== targetStyleName) {
        map.setStyle(isDark ? darkStyle : lightStyle, { diff: false });
      }
    });

    // Setup bounds (only used when data-zoom-to-cases is true)
    const bounds = new mapboxgl.LngLatBounds();

    eventBus.on("map:playback_stopped", () => {
      isPlaybackActive = false;
      if (mapInitialized) {
        updateTrackSources(tracksData, map);
        updateCases(casePositions, map);
      }
    });

    function getLatestPositionsFromTracks(tracks) {
      // Calculate latest positions from tracks
      return Object.values(tracks).map((track) => {
        const firstPos = track.positions[0];
        const secondPos = track.positions[1];
        // Calculate course from track.positions
        let course = calculateHeading(secondPos, firstPos) || 0;
        const speed = calculateSpeed(secondPos, firstPos);
        return {
          lat: firstPos[1],
          lon: firstPos[2],
          id: track.id,
          type: track.type,
          actor: track.actor,
          name: track.name,
          timestamp: firstPos[0],
          course: course,
          speed: speed,
          favourite: track.favourite,
        };
      });
    }

    function updateTrackSources(tracks, map) {
      if (!map) return;
      // Update tracks and positions sources
      if (map.getSource("all-tracks")) {
        map.getSource("all-tracks").setData({
          type: "FeatureCollection",
          features: tracksToFeatures(tracks),
        });
      } else {
        console.error("NO LAYER");
      }

      if (map.getSource("positions")) {
        const latestPositions = getLatestPositionsFromTracks(tracks);
        map.getSource("positions").setData({
          type: "FeatureCollection",
          features: latestPositionsToFeatures(latestPositions),
        });
      }
    }

    function updateCases(cases, map) {
      if (!map) return;
      console.log("Updating cases");
      const caseFeatures = casePositionsToFeatures(cases);
      // Update the cases source data
      if (map.getSource("cases")) {
        map.getSource("cases").setData({
          type: "FeatureCollection",
          features: caseFeatures,
        });
      }
      console.log("HERE");
    }

    function updateBounds(map, bounds, zoomToCases) {
      if (zoomToCases && !bounds.isEmpty()) {
        map.fitBounds(bounds, {
          maxZoom: 7,
          padding: 100,
          animate: false,
        });
      }
    }

    function initializeMap() {
      console.log("MAP LOADED");

      const isDark = getThemeIsDark();

      if (!fplManager) {
        fplManager = new FPLManager(map);
      }

      addBackgroundLayers(map, isDark);
      addVesselLayers(map, isDark);
      const caseFeatures = casePositionsToFeatures(casePositions);
      addCaseLayers(map, caseFeatures, isDark);
      fplManager.initialize(isDark);

      if (pendingTracks) {
        console.log("Has pending tracks");
        updateTrackSources(pendingTracks, map);
        tracksData = pendingTracks;
        pendingTracks = null;
      } else {
        updateTrackSources(tracksData, map);
      }

      // Update cases with initial positions
      updateCases(casePositions, map);
    }

    function setupMapHandlers() {
      const clickableLayers = [
        "cases",
        "aircrafts.state.point",
        "aircrafts.ngo.point",
        "ships.ngo.point",
        "ships.other.point",
        "temp-markers-layer",
        "oilAndGasPlatforms",
      ];

      // Add click interaction for position, case and temp markers
      map.on("click", clickableLayers, (e) => {
        const coordinates = e.features[0].geometry.coordinates.slice();
        const properties = {
          ...e.features[0].properties,
          lat: e.lngLat.lat,
          lon: e.lngLat.lng,
        };

        while (Math.abs(e.lngLat.lng - coordinates[0]) > 180) {
          coordinates[0] += e.lngLat.lng > coordinates[0] ? 360 : -360;
        }
        new mapboxgl.Popup()
          .setLngLat(coordinates)
          .setHTML(getPopupContent(properties))
          .addClassName("dark:text-black")
          .addTo(map);

        // Update coordinates display on click
        eventBus.dispatch("map:mousemove", { lngLat: e.lngLat });
      });

      // Change cursor to pointer when hovering over markers
      map.on("mouseenter", clickableLayers, () => {
        map.getCanvas().style.cursor = "pointer";
      });

      map.on("mouseleave", clickableLayers, () => {
        map.getCanvas().style.cursor = "crosshair";
      });

      map.on("dragstart", clickableLayers, () => {
        map.getCanvas().style.cursor = "";
      });

      map.on("dragstop", clickableLayers, () => {
        map.getCanvas().style.cursor = "crosshair";
      });

      // Extend bounds to ensure all cases are shown
      casePositions.forEach((caseData) => {
        if (caseData.positions) {
          caseData.positions.forEach((pos) => bounds.extend([pos[2], pos[1]]));
        }
      });

      updateBounds(map, bounds, zoomToCases);

      // Add mouse move coordinates display
      map.on("mousemove", (e) => {
        eventBus.dispatch("map:mousemove", { lngLat: e.lngLat });
      });

      const isEmbedded = el.classList.contains("embedded");
      if (!isEmbedded) {
        if (currentMarkerManager) {
          currentMarkerManager.destroy();
        }
        currentMarkerManager = new MarkerManager(map);
        currentMarkerManager.loadMarkers();

        // Make showTrack available to popups
        new TrackInspection(map, positionData);
      }
    }

    function handleSettingsChanged(e, tracksData, currentMap) {
      const { keys, value } = e.detail;
      const visibility = value ? "visible" : "none";
      if (!currentMap) return;

      if (keys.includes("trackWindow")) {
        updateTrackSources(tracksData, currentMap);
      }

      // background layers
      if (
        keys.length === 3 &&
        keys[0] === VISIBILITY &&
        keys[1] === BACKGROUND
      ) {
        const layerKey = keys[2];
        const backgroundLayerMapping = {
          sarAndMilitary: ["sarZone", "tunisiaMilArea"],
          grid: ["grid-lines", "grid-points"],
        };
        const layerIds = backgroundLayerMapping[layerKey] || [layerKey];
        layerIds.forEach((id) => {
          if (currentMap.getLayer(id))
            currentMap.setLayoutProperty(id, "visibility", visibility);
        });
        return;
      }

      // Map settings to vessel layers (aircraft tracks are shown using two layers)
      const vesselMapping = { visibility: {} };
      const settings = settingsProvider.get();
      for (const category in settings.visibility) {
        if (category === BACKGROUND) continue;
        vesselMapping.visibility[category] = {};
        for (const subCategory in settings.visibility[category]) {
          vesselMapping.visibility[category][subCategory] = {
            point: [`${category}.${subCategory}.point`],
            track: [`${category}.${subCategory}.track`],
          };
          if (category === AIRCRAFTS) {
            vesselMapping.visibility[category][subCategory].track.push(
              `${category}.${subCategory}.trackpoints`,
            );
          }
        }
      }

      let layerIds = vesselMapping;
      for (const key of keys) {
        if (layerIds && typeof layerIds === "object") {
          layerIds = layerIds[key];
        } else {
          layerIds = undefined;
          break;
        }
      }

      if (layerIds && Array.isArray(layerIds)) {
        layerIds.forEach((id) => {
          if (currentMap.getLayer(id))
            currentMap.setLayoutProperty(id, "visibility", visibility);
        });
      }
    }

    function setupUIInteractivity() {
      const isEmbedded = el.classList.contains("embedded");
      const self = this;

      new NotificationTools();

      if (!isEmbedded) {
        const toolButtons = {
          marker: document.getElementById("add-marker-btn"),
          playback: document.getElementById("playback-toggle-btn"),
          settings: document.getElementById("settings-btn"),
        };

        // Handle tool button clicks
        Object.entries(toolButtons).forEach(([id, btn]) => {
          if (btn) {
            btn.addEventListener("click", () => {
              console.log(`[UI] Tool button clicked: ${id}`);
              const payload = id === "marker" ? { action: "add" } : {};
              if (toolStateManager.getActiveTool() === id) {
                toolStateManager.setActiveTool(
                  null,
                  {},
                  "user",
                  self.pushEvent.bind(self),
                );
              } else {
                toolStateManager.setActiveTool(
                  id,
                  payload,
                  "user",
                  self.pushEvent.bind(self),
                );
              }
            });
          }
        });

        // Handle button style updates
        eventBus.on("tool:state_changed", ({ detail: { activeTool } }) => {
          Object.entries(toolButtons).forEach(([id, btn]) => {
            if (!btn) return;
            const isActive = id === activeTool;
            const activeClasses = (btn.dataset.activeClass || "")
              .split(" ")
              .filter((c) => c);
            const inactiveClasses = (btn.dataset.inactiveClass || "")
              .split(" ")
              .filter((c) => c);

            if (isActive) {
              btn.classList.remove(...inactiveClasses);
              btn.classList.add(...activeClasses);
            } else {
              btn.classList.remove(...activeClasses);
              btn.classList.add(...inactiveClasses);
            }
          });
        });

        // Handle keyboard shortcuts
        window.addEventListener("keydown", (e) => {
          if (
            e.target.tagName === "INPUT" ||
            e.target.tagName === "TEXTAREA" ||
            e.target.isContentEditable
          ) {
            return;
          }
          const currentTool = toolStateManager.getActiveTool();
          switch (e.key) {
            case "m":
              e.preventDefault();
              toolStateManager.setActiveTool(
                "marker",
                { action: "add" },
                "user",
                self.pushEvent.bind(self),
              );
              break;
            case ",":
              e.preventDefault();
              toolStateManager.setActiveTool(
                "settings",
                {},
                "user",
                self.pushEvent.bind(self),
              );
              break;
            case "Escape":
              if (currentTool) {
                e.preventDefault();
                toolStateManager.setActiveTool(
                  null,
                  {},
                  "user",
                  self.pushEvent.bind(self),
                );
              }
              break;
          }
        });

        initializeLayerTogglesUI();
        new TrackInspection(map, positionData);
      }

      new ContextMenuTools(map);
      eventBus.on("settings:updated", (e) =>
        handleSettingsChanged(e, tracksData, map),
      );
      new MeasurementTools(map);

      if (!isEmbedded) {
        const playbackManager = new PlaybackManager(map, positionData);
        eventBus.on("settings:timezone_changed", () => {
          playbackManager.updateTimeDisplay();
        });
        console.log("Map-dependent UI initialized");
      } else {
        console.log("Map-dependent UI initialized (embedded mode)");
      }
    }

    map.on("style.load", () => {
      initializeMap();
      setupMapHandlers();

      if (!mapInitialized) {
        mapInitialized = true;
      }
    });
  },
};

export const LayerToggle = {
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
      // This could be "Latest only" or "Custom"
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
  },
};
