import mapboxgl from "mapbox-gl";
import { getPopupContent } from "./popup_templates.js";
import { NotificationTools } from "./notification_tools.js";
import { MeasurementTools } from "./measurement_tools.js";
import { ContextMenuTools } from "./context_menu_tools.js";
import {
  addBackgroundLayers,
  addVesselLayers,
  addCaseLayers,
  initializeLayerTogglesUI,
  casePositionsToFeatures,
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
import { MapDataManager } from "./map_data_manager.js";

export const Mapbox = {
  mounted() {
    const self = this;
    const el = this.el;
    let mapInitialized = false;
    let fplManager = null;
    let currentMarkerManager = null;

    if (!mapboxgl.supported()) {
      console.log(
        "Mapbox not supported (WebGL missing), skipping Mapbox initialization",
      );
      setupUIInteractivity.call(this, null);
      return;
    }

    mapboxgl.accessToken = el.dataset.token;
    const isDark = getThemeIsDark();
    const lightStyle = "mapbox://styles/docsaibo/cmbunee06016101sc8rd97n9v/";
    const darkStyle = "mapbox://styles/docsaibo/cmgj2vexx003101qz9swt5c6n/";

    const map = new mapboxgl.Map({
      container: el,
      style: isDark ? darkStyle : lightStyle,
      center: [15, 35],
      zoom: 6,
      failIfMajorPerformanceCaveat: false,
    });
    map.addControl(new mapboxgl.NavigationControl());
    map.getCanvas().style.cursor = "crosshair";

    // Initialize Data Manager
    this.dataManager = new MapDataManager(this, map);

    // Sync state with server on initial load
    this.handleEvent("set_initial_tool", ({ tool, payload }) => {
      toolStateManager.setActiveTool(
        tool,
        payload,
        "server",
        self.pushEvent.bind(self),
      );
    });

    eventBus.on("data:tracks_requested", () => {
      self.pushEvent("request_tracks", {});
    });

    window.addEventListener("phx:set-theme", (_e) => {
      const isDark = getThemeIsDark();
      const currentStyle = map.getStyle().name;
      const targetStyleName = isDark ? "Mapbox Dark" : "Mapbox Light";

      if (currentStyle !== targetStyleName) {
        map.setStyle(isDark ? darkStyle : lightStyle, { diff: false });
      }
    });

    const bounds = new mapboxgl.LngLatBounds();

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

      const caseFeatures = casePositionsToFeatures(
        self.dataManager.casePositions,
      );
      addCaseLayers(map, caseFeatures, isDark);
      fplManager.initialize(isDark);

      if (self.dataManager.pendingTracks) {
        self.dataManager.updateTrackSources();
        self.dataManager.pendingTracks = null;
      } else {
        self.dataManager.updateTrackSources();
      }

      self.dataManager.updateCases();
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

        eventBus.dispatch("map:mousemove", { lngLat: e.lngLat });
      });

      map.on("mouseenter", clickableLayers, () => {
        map.getCanvas().style.cursor = "pointer";
      });

      map.on("mouseleave", clickableLayers, () => {
        map.getCanvas().style.cursor = "crosshair";
      });

      map.on("dragstart", () => {
        map.getCanvas().style.cursor = "";
      });

      map.on("dragstop", () => {
        map.getCanvas().style.cursor = "crosshair";
      });

      const zoomToCases = el.dataset.zoomToCases
        ? JSON.parse(el.dataset.zoomToCases)
        : false;
      self.dataManager.casePositions.forEach((caseData) => {
        if (caseData.positions) {
          caseData.positions.forEach((pos) => bounds.extend([pos[2], pos[1]]));
        }
      });

      updateBounds(map, bounds, zoomToCases);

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

        const positionData = {
          tracks: self.dataManager.tracksData,
          cases: self.dataManager.casePositions,
        };
        new TrackInspection(map, positionData);
      }
    }

    function handleSettingsChanged(e, currentMap) {
      const { keys, value } = e.detail;
      const visibility = value ? "visible" : "none";
      if (!currentMap) return;

      if (keys.includes("trackWindow")) {
        self.dataManager.updateTrackSources();
      }

      if (
        keys.length === 3 &&
        keys[0] === VISIBILITY &&
        keys[1] === BACKGROUND
      ) {
        const backgroundLayerMapping = {
          sarAndMilitary: ["sarZone", "tunisiaMilArea"],
          grid: ["grid-lines", "grid-points"],
        };
        const layerIds = backgroundLayerMapping[keys[2]] || [keys[2]];
        layerIds.forEach((id) => {
          if (currentMap.getLayer(id))
            currentMap.setLayoutProperty(id, "visibility", visibility);
        });
        return;
      }

      const vesselMapping = getVesselMapping();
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

    function getVesselMapping() {
      const mapping = { visibility: {} };
      const settings = settingsProvider.get();
      for (const category in settings.visibility) {
        if (category === BACKGROUND) continue;
        mapping.visibility[category] = {};
        for (const subCategory in settings.visibility[category]) {
          mapping.visibility[category][subCategory] = {
            point: [`${category}.${subCategory}.point`],
            track: [`${category}.${subCategory}.track`],
          };
          if (category === AIRCRAFTS) {
            mapping.visibility[category][subCategory].track.push(
              `${category}.${subCategory}.trackpoints`,
            );
          }
        }
      }
      return mapping;
    }

    function setupUIInteractivity(currentMap) {
      const isEmbedded = el.classList.contains("embedded");
      new NotificationTools();

      if (!isEmbedded) {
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
        if (currentMap) {
          const positionData = {
            tracks: self.dataManager.tracksData,
            cases: self.dataManager.casePositions,
          };
          new TrackInspection(currentMap, positionData);
        }
      }

      if (currentMap) {
        new ContextMenuTools(currentMap);
        eventBus.on("settings:updated", (e) =>
          handleSettingsChanged(e, currentMap),
        );
        new MeasurementTools(currentMap);
      }

      if (!isEmbedded) {
        if (currentMap) {
          const positionData = {
            tracks: self.dataManager.tracksData,
            cases: self.dataManager.casePositions,
          };
          const playbackManager = new PlaybackManager(currentMap, positionData);
          eventBus.on("settings:timezone_changed", () => {
            playbackManager.updateTimeDisplay();
          });
        }
        console.log("Map-dependent UI initialized");
      }
    }

    map.on("style.load", () => {
      initializeMap();
      setupMapHandlers();
      if (!mapInitialized) {
        mapInitialized = true;
      }
    });

    setupUIInteractivity.call(this, map);
    this.dataManager.syncInitialData(el.dataset);
  },
};
