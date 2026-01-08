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
import { MarkerWindow } from "./marker_window.js";
import { TrackInspection } from "./track_inspection_tools.js";
import { PlaybackManager } from "./playback_tools.js";
import { eventBus } from "./event_bus.js";
import {
  settingsProvider,
  VISIBILITY,
  BACKGROUND,
  AIRCRAFTS,
  SHIPS,
} from "./settings_provider.js";
import { getThemeIsDark } from "./theme.js";
import { parseFPL } from "./fpl_parser.js";
import { FPLManager } from "./fpl_manager.js";
import { VESSEL_LAYER_STATES } from "./constants.js";

export const Mapbox = {
  mounted() {
    const self = this;
    let tracksData = {};
    const positionData = {
      tracks: tracksData,
      cases: [],
    };
    let isPlaybackActive = false;

    this.handleEvent("position_update", (payload) =>
      eventBus.dispatch("position:update", payload),
    );
    this.handleEvent("track_update", (payload) =>
      eventBus.dispatch("track:update", payload),
    );
    this.handleEvent("load_tracks", (payload) =>
      eventBus.dispatch("tracks:load", payload),
    );
    this.handleEvent("case_update", (payload) =>
      eventBus.dispatch("cases:update", payload),
    );

    eventBus.on("tracks:request_all", () => {
      self.pushEvent("request_tracks", {});
    });

    eventBus.on("playback:started", () => {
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
        eventBus.dispatch("tracks:request_all", {});
      }
    }

    function processTrackUpdate(payload, tracks) {
      const { track } = payload;
      tracks[track.id] = track;
    }

    function updateCoordinatesDisplay(lngLat) {
      const coordinatesText = document.getElementById("coordinates-text");
      if (coordinatesText) {
        const decimal = `${lngLat.lat.toFixed(4)}, ${lngLat.lng.toFixed(4)}`;
        const dms = formatLatLonDMS(lngLat.lat, lngLat.lng);
        coordinatesText.textContent = `${dms} (${decimal})`;
      }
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

    eventBus.on("playback:stopped", () => {
      isPlaybackActive = false;
      updateTrackSources(tracksData);
      updateCases(casePositions);
    });

    eventBus.on("position:update", (e) => {
      const payload = e.detail;
      console.log("POSITION UPDATE:", payload.id);
      processPositionUpdate(payload, tracksData);
      if (!isPlaybackActive) updateTrackSources(tracksData);
    });

    eventBus.on("track:update", (e) => {
      const payload = e.detail;
      console.log(
        "TRACK UPDATE ARRIVED",
        payload.track.id,
        new Date().toISOString(),
      );
      processTrackUpdate(payload, tracksData);
      if (!isPlaybackActive) updateTrackSources(tracksData);
    });

    eventBus.on("tracks:load", (e) => {
      const { tracks } = e.detail;
      console.log("POSITIONS ARRIVED", new Date().toISOString());
      // Store tracks for later use in popups
      tracksData = tracks.reduce((acc, track) => {
        acc[track.id] = track;
        return acc;
      }, {});
      positionData.tracks = tracksData;

      if (window.map) {
        console.log("APPLYING NOW");
        updateTrackSources(tracksData);
      } else {
        pendingTracks = tracksData;
      }
    });

    eventBus.on("cases:update", (e) => {
      const { case_positions } = e.detail;
      console.log(
        "CASE UPDATE ARRIVED",
        case_positions.length,
        new Date().toISOString(),
      );
      casePositions = case_positions;
      positionData.cases = case_positions;
      if (window.map) {
        updateCases(case_positions);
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

    function updateTrackSources(tracks) {
      if (!window.map) return;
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

    function updateCases(cases) {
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

    function updateBounds() {
      if (zoomToCases && !bounds.isEmpty()) {
        map.fitBounds(bounds, {
          maxZoom: 7,
          padding: 100,
          animate: false,
        });
      }
    }

    function loadFile(callback, accept) {
      const input = document.createElement("input");
      input.type = "file";
      if (accept) input.accept = accept;
      input.onchange = (e) => {
        const file = e.target.files[0];
        if (!file) return;
        const reader = new FileReader();
        reader.onload = (event) => {
          callback(event.target.result);
        };
        reader.readAsText(file);
      };
      input.click();
    }

    function initializeMap() {
      console.log("MAP LOADED");
      window.map = map; // Assign map to window for global access

      const isEmbedded = el.classList.contains("embedded");
      const isDark = getThemeIsDark();
      const fplManager = new FPLManager(map);

      addBackgroundLayers(map, isDark);
      addVesselLayers(map, isDark);
      const caseFeatures = casePositionsToFeatures(casePositions);
      addCaseLayers(map, caseFeatures, isDark);
      fplManager.initialize(isDark);

      if (pendingTracks) {
        console.log("Has pending tracks");
        updateTrackSources(pendingTracks);
        tracksData = pendingTracks;
        pendingTracks = null;
      } else {
        updateTrackSources(tracksData);
      }

      // Update cases with initial positions
      updateCases(casePositions);

      /////////////////////////////////
      // INTERACTIVITY   //////////////
      /////////////////////////////////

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
        updateCoordinatesDisplay(e.lngLat);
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
      updateBounds();

      // Initialize notification and context menu tools
      new NotificationTools();
      new ContextMenuTools(map);

      eventBus.on("settings:changed", (e) => {
        const { keys, value } = e.detail;
        const visibility = value ? "visible" : "none";
        const map = window.map;
        if (!map) return;

        if (keys.includes("trackWindow")) {
          updateTrackSources(tracksData);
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
            if (map.getLayer(id))
              map.setLayoutProperty(id, "visibility", visibility);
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
            if (map.getLayer(id))
              map.setLayoutProperty(id, "visibility", visibility);
          });
        }
      });

      new MeasurementTools(map);

      // Add mouse move coordinates display
      map.on("mousemove", (e) => {
        updateCoordinatesDisplay(e.lngLat);
      });

      // Only initialize fullscreen features if the map is not embedded
      if (!isEmbedded) {
        const markerManager = new MarkerManager(map);

        // Make showTrack available to popups
        new TrackInspection(map, positionData);
        markerManager.loadMarkers();

        // Initialize marker window
        new MarkerWindow(markerManager);

        // Initialize playback tools
        const playbackManager = new PlaybackManager(map, positionData);

        window.addEventListener("keydown", (e) => {
          if (
            e.target.tagName === "INPUT" ||
            e.target.tagName === "TEXTAREA" ||
            e.target.isContentEditable
          ) {
            return;
          }
          switch (e.key) {
            case "m":
              eventBus.dispatch("marker:open");
              break;
            case ",":
              document.getElementById("settings-btn")?.click();
              break;
          }
        });

        eventBus.on("timezone:changed", () => {
          // Track inspection popup is transient, so no re-render needed.
          // Playback time display needs update.
          playbackManager.updateTimeDisplay();
        });

        console.log("MAP FINISHED");

        // Setup import/export buttons
        const importBtn = document.getElementById("import-btn");
        if (importBtn)
          importBtn.addEventListener("click", () =>
            markerManager.importFromFile(),
          );
        const exportBtn = document.getElementById("export-btn");
        if (exportBtn)
          exportBtn.addEventListener("click", () =>
            markerManager.downloadExportFile(),
          );
        const removeAllBtn = document.getElementById("remove-all-markers-btn");
        if (removeAllBtn)
          removeAllBtn.addEventListener("click", () =>
            markerManager.removeAllMarkers(),
          );

        // Setup FPL buttons
        const importFplBtn = document.getElementById("import-fpl-btn");
        if (importFplBtn) {
          importFplBtn.addEventListener("click", () => {
            loadFile((content) => {
              const feature = parseFPL(content);
              if (feature) {
                fplManager.updateFplLayer(feature);
              } else {
                alert("Could not parse FPL file.");
              }
            }, ".fpl, .xml");
          });
        }

        const clearFplBtn = document.getElementById("clear-fpl-btn");
        if (clearFplBtn) {
          clearFplBtn.addEventListener("click", () =>
            fplManager.clearFplLayer(),
          );
        }
        const baseLayersBtn = document.getElementById("base-layers-btn");
        const baseLayersMenu = document.getElementById("base-layers-menu");
        const importExportBtn = document.getElementById("import-export-btn");
        const importExportMenu = document.getElementById("import-export-menu");

        if (baseLayersBtn && baseLayersMenu && importExportMenu) {
          baseLayersBtn.addEventListener("click", () => {
            baseLayersMenu.classList.toggle("hidden");
            importExportMenu.classList.add("hidden");
          });
        }

        if (importExportBtn && importExportMenu && baseLayersMenu) {
          importExportBtn.addEventListener("click", () => {
            importExportMenu.classList.toggle("hidden");
            baseLayersMenu.classList.add("hidden");
          });
        }

        // Initialize layer toggles
        initializeLayerTogglesUI();
      } else {
        console.log("MAP FINISHED (embedded mode)");
      }
    }
    map.on("style.load", initializeMap);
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
      eventBus.on("settings:changed", () => this.updateVesselToggleLabel());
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
