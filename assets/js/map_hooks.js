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
  loadLayerVisibility,
  initializeLayerTogglesUI,
} from "./map_layer_manager.js";
import { MarkerManager } from "./temporary_marker_tools.js";
import { MarkerWindow } from "./marker_window.js";
import { TrackInspection } from "./track_inspection_tools.js";
import { PlaybackManager } from "./playback_tools.js";

export const Mapbox = {
  mounted() {
    const self = this;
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
          `Received update for position without having a track: ${id}. Requesting from server.`,
        );
        self.pushEvent("request_tracks", {});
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

    loadLayerVisibility();

    let casePositions = el.dataset.casePositions
      ? JSON.parse(el.dataset.casePositions)
      : [];

    let zoomToCases = el.dataset.zoomToCases
      ? JSON.parse(el.dataset.zoomToCases)
      : false;

    let tracksData = {};
    let pendingTracks = null;
    let pendingTrackUpdate = null;
    let playbackManager = null;
    const lightStyle = "mapbox://styles/docsaibo/cmbunee06016101sc8rd97n9v/";
    const darkStyle = "mapbox://styles/docsaibo/cmgj2vexx003101qz9swt5c6n/";
    const isDark = document.documentElement.classList.contains("dark");

    const map = new mapboxgl.Map({
      container: el,
      style: isDark ? darkStyle : lightStyle,
      center: [15, 35],
      zoom: 6,
    });
    // Add zoom and rotation controls to the map.
    map.addControl(new mapboxgl.NavigationControl());

    map.getCanvas().style.cursor = "crosshair";

    window.addEventListener("theme-changed", (e) => {
      const { isDark } = e.detail;
      if (map) {
        map.setStyle(isDark ? darkStyle : lightStyle, { diff: false });
      }
    });

    // Setup bounds (only used when data-zoom-to-cases is true)
    const bounds = new mapboxgl.LngLatBounds();

    this.handleEvent("position_update", (payload) => {
      console.log("POSITION UPDATE:", payload.id);
      if (playbackManager && playbackManager.active) {
        playbackManager.handleLiveUpdate(payload, "position");
      } else {
        processPositionUpdate(payload, tracksData);
        updateTrackSources(tracksData);
      }
    });

    function getLatestPositionsFromTracks(tracks) {
      // Calculate latest positions from tracks
      return Object.values(tracks).map((track) => {
        const firstPos = track.positions[0];
        const secondPos = track.positions[1];
        // Calculate course from track.positions
        let course = calculateHeading(secondPos, firstPos) || firstPos[3] || 0;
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

    this.handleEvent("load_tracks", ({ tracks }) => {
      console.log("POSITIONS ARRIVED", new Date().toISOString());
      // Store tracks for later use in popups
      tracksData = tracks.reduce((acc, track) => {
        acc[track.id] = track;
        return acc;
      }, {});

      if (window.map) {
        console.log("APPLYING NOW");
        updateTrackSources(tracksData);
        if (playbackManager) {
          playbackManager.setTracks(tracksData);
        }
      } else {
        pendingTracks = tracksData;
      }
    });

    this.handleEvent("track_update", ({ track }) => {
      console.log("TRACK UPDATE ARRIVED", track.id, new Date().toISOString());
      const payload = { track };
      if (playbackManager && playbackManager.active) {
        playbackManager.handleLiveUpdate(payload, "track");
      } else {
        processTrackUpdate(payload, tracksData);
        if (window.map) {
          updateTrackSources(tracksData);
        } else {
          pendingTrackUpdate = track;
        }
      }
    });

    this.handleEvent("case_update", ({ case_positions }) => {
      console.log(
        "CASE UPDATE ARRIVED",
        case_positions.length,
        new Date().toISOString(),
      );

      if (window.map) {
        updateCases(case_positions);
        // Update casePositions array
        casePositions = case_positions;
      }
    });

    function updateBounds() {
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
      window.map = map; // Assign map to window for global access

      const isDark = document.documentElement.classList.contains("dark");

      addBackgroundLayers(map, isDark);
      addVesselLayers(map, isDark);
      const caseFeatures = casePositionsToFeatures(casePositions);
      addCaseLayers(map, caseFeatures, isDark);

      if (pendingTracks) {
        console.log("Has pending tracks");
        updateTrackSources(pendingTracks);
        tracksData = pendingTracks;
        pendingTracks = null;
      } else {
        updateTrackSources(tracksData);
      }
      if (pendingTrackUpdate) {
        console.log("Has pending tracks update");
        tracksData[pendingTrackUpdate.id] = pendingTrackUpdate;
        pendingTrackUpdate = null;
        updateTrackSources(tracksData);
      }

      // Update cases with initial positions
      updateCases(casePositions);

      /////////////////////////////////
      // INTERACTIVITY   //////////////
      /////////////////////////////////

      const clickableLayers = [
        "cases",
        "positions-aircraft",
        "positions-airborne",
        "positions-favships",
        "positions-ships",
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
      const notificationTools = new NotificationTools();
      const contextMenuTools = new ContextMenuTools(map);
      contextMenuTools.setNotification(notificationTools);

      const markerManager = new MarkerManager(map);
      window.removeMarker = markerManager.removeMarker.bind(markerManager);

      contextMenuTools.setAddMarkerCallback(
        markerManager.addTemporaryMarker.bind(markerManager),
      );
      contextMenuTools.setMeasureCallback((lngLat) => {
        measurementTools.toggleMeasurement(lngLat, true);
      });

      // Temporary markers management
      const measurementTools = new MeasurementTools(map);

      // Add mouse move coordinates display
      map.on("mousemove", (e) => {
        updateCoordinatesDisplay(e.lngLat);
      });

      // Make showTrack available to popups
      const trackInspection = new TrackInspection(map);
      window.startTrackInspection = (id) => {
        // Close any existing popups
        document
          .querySelectorAll(".mapboxgl-popup")
          .forEach((popup) => popup.remove());
        trackInspection.start(tracksData[id]);
      };
      markerManager.loadMarkers();

      // Initialize marker window
      if (document.getElementById("add-marker-btn")) {
        new MarkerWindow(markerManager);
      } else {
        console.log("Did not find marker window");
      }

      playbackManager = new PlaybackManager(map);
      playbackManager.setTracks(tracksData);
      playbackManager.setUpdateProcessors(
        processPositionUpdate,
        processTrackUpdate,
      );
      playbackManager.onStop = () => {
        updateTrackSources(tracksData);
        updateCases(casePositions);
      };

      console.log("MAP FINISHED");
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

      initializeLayerTogglesUI();
    }
    map.on("style.load", initializeMap);
  },
};

export const LayerToggle = {
  mounted() {
    this.el.addEventListener("click", (e) => {
      e.preventDefault();
      e.stopPropagation();

      const layer = this.el.getAttribute("phx-value-layer");

      if (["aircraft", "ship"].includes(layer)) {
        toggleVesselTypeLayers(layer, this.el);
        return;
      }

      // fallback for other layers
      toggleBackgroundLayer(layer, this.el);
    });
  },
};
