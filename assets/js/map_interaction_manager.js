import mapboxgl from "mapbox-gl";
import { eventBus } from "./event_bus.js";
import { toolStateManager } from "./tool_state_manager.js";
import { getPopupContent } from "./popup_templates.js";
import { NotificationTools } from "./notification_tools.js";
import { MarkerManager } from "./marker_manager.js";
import { TrackInspection } from "./track_inspection_tools.js";
import { ContextMenuTools } from "./context_menu_tools.js";
import { MeasurementTools } from "./measurement_tools.js";
import { PlaybackManager } from "./playback_tools.js";
import { initializeLayerTogglesUI } from "./map_layer_manager.js";
import { pixelAlignPopup } from "./popup_alignment.js";
import {
  settingsProvider,
  VISIBILITY,
  BACKGROUND,
  AIRCRAFTS,
  SHIPS,
} from "./settings_provider.js";

export class MapInteractionManager {
  constructor(hook, map, dataManager) {
    this.hook = hook;
    this.map = map;
    this.dataManager = dataManager;
    this.el = hook.el;
    this.hasTool = hook.hasTool || (() => false);
    this.currentMarkerManager = null;
    this.playbackManager = null;
    this.trackInspection = null;
    this.contextMenuTools = null;
    this.measurementTools = null;

    this.setupMapHandlers();
    this.setupUIInteractivity();
    this.setupSettingsListeners();
  }

  onKeyDown = (e) => {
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
          this.hook.pushIfConnected,
        );
        break;
      case ",":
        e.preventDefault();
        toolStateManager.setActiveTool(
          "settings",
          {},
          "user",
          this.hook.pushIfConnected,
        );
        break;
      case "Escape":
        if (currentTool) {
          e.preventDefault();
          toolStateManager.setActiveTool(
            null,
            {},
            "user",
            this.hook.pushIfConnected,
          );
        }
        break;
    }
  };

  onSettingsUpdated = (e) => {
    this.handleSettingsChanged(e);
  };

  onTimezoneChanged = () => {
    if (this.playbackManager) {
      this.playbackManager.updateTimeDisplay();
    }
  };

  setupMapHandlers() {
    if (!this.map) return;

    const clickableLayers = [];

    if (this.hasTool("case_popups")) {
      clickableLayers.push("cases");
    }

    if (this.hasTool("vessel_layers")) {
      clickableLayers.push(
        "aircrafts.state.point",
        "aircrafts.ngo.point",
        "aircrafts.other.point",
        "ships.ngo.point",
        "ships.other.point",
      );
    }

    if (this.hasTool("marker_tools")) {
      clickableLayers.push("temp-markers-layer");
    }

    if (this.hasTool("background_layers")) {
      clickableLayers.push("oilAndGasPlatforms");
    }

    if (clickableLayers.length === 0) return;

    this.map.on("click", clickableLayers, (e) => {
      const coordinates = e.features[0].geometry.coordinates.slice();
      const properties = {
        ...e.features[0].properties,
        lat: e.lngLat.lat,
        lon: e.lngLat.lng,
      };

      while (Math.abs(e.lngLat.lng - coordinates[0]) > 180) {
        coordinates[0] += e.lngLat.lng > coordinates[0] ? 360 : -360;
      }
      const popup = pixelAlignPopup(new mapboxgl.Popup())
        .setLngLat(coordinates)
        .setHTML(getPopupContent(properties))
        .addClassName("dark:text-black")
        .addTo(this.map);

      const popupEl = popup.getElement();
      if (popupEl) {
        popupEl.addEventListener("click", (event) => {
          const inspectButton = event.target.closest(
            "[data-action='track:inspect']",
          );
          if (!inspectButton) return;

          eventBus.dispatch("track:inspect", {
            id: inspectButton.dataset.trackId,
          });
          popup.remove();
        });
      }

      eventBus.dispatch("map:mousemove", { lngLat: e.lngLat });
    });

    this.map.on("mouseenter", clickableLayers, () => {
      this.map.getCanvas().style.cursor = "pointer";
    });

    this.map.on("mouseleave", clickableLayers, () => {
      this.map.getCanvas().style.cursor = "crosshair";
    });

    this.map.on("dragstart", () => {
      this.map.getCanvas().style.cursor = "";
    });

    this.map.on("dragend", () => {
      this.map.getCanvas().style.cursor = "crosshair";
    });

    this.map.on("mousemove", (e) => {
      eventBus.dispatch("map:mousemove", { lngLat: e.lngLat });
    });

    this.fitBoundsToCases();
  }

  fitBoundsToCases() {
    const zoomToCases = this.el.dataset.zoomToCases
      ? JSON.parse(this.el.dataset.zoomToCases)
      : false;
    if (!zoomToCases) return;

    const bounds = new mapboxgl.LngLatBounds();
    this.dataManager.casePositions.forEach((caseData) => {
      if (caseData.positions) {
        caseData.positions.forEach((pos) => bounds.extend([pos[2], pos[1]]));
      }
    });

    if (!bounds.isEmpty()) {
      this.map.fitBounds(bounds, {
        maxZoom: 7,
        padding: 100,
        animate: false,
      });
    }
  }

  setupUIInteractivity() {
    new NotificationTools();

    if (this.hasTool("keyboard_shortcuts")) {
      window.addEventListener("keydown", this.onKeyDown);
    }

    if (this.hasTool("layer_toggles")) {
      initializeLayerTogglesUI();
    }

    if (this.hasTool("marker_tools")) {
      if (this.currentMarkerManager) {
        this.currentMarkerManager.destroy();
      }
      if (this.map) {
        this.currentMarkerManager = new MarkerManager(this.map);
        this.currentMarkerManager.loadMarkers();
      }
    }

    if (this.map) {
      if (this.hasTool("track_inspection")) {
        this.trackInspection = new TrackInspection(this.map, this.dataManager);
      }

      if (this.hasTool("playback")) {
        this.playbackManager = new PlaybackManager(this.map, this.dataManager);

        eventBus.on("settings:timezone_changed", this.onTimezoneChanged);
      }
    }

    if (this.map && this.hasTool("context_menu")) {
      this.contextMenuTools = new ContextMenuTools(this.map);
    }

    if (this.map && this.hasTool("measurement")) {
      this.measurementTools = new MeasurementTools(this.map);
      window.measurementTools = this.measurementTools;
    }
  }

  setupSettingsListeners() {
    if (!this.map) return;
    eventBus.on("settings:updated", this.onSettingsUpdated);
  }

  handleSettingsChanged(e) {
    const { keys, value } = e.detail;
    const visibility = value ? "visible" : "none";
    const isVesselVisibilitySetting =
      keys.length === 4 && keys[0] === VISIBILITY && keys[1] !== BACKGROUND;

    if (keys.includes("trackWindow") || isVesselVisibilitySetting) {
      this.dataManager.updateTrackSources();
    }

    if (keys.length === 3 && keys[0] === VISIBILITY && keys[1] === BACKGROUND) {
      const backgroundLayerMapping = {
        sarAndMilitary: ["sarZone", "tunisiaMilArea"],
      };
      const extension = (this.hook.backgroundMapLayers || []).find((layer) => layer.id === keys[2]);
      const layerIds = extension
        ? extension.layers_light.map((layer) => layer.id)
        : backgroundLayerMapping[keys[2]] || [keys[2]];
      layerIds.forEach((id) => {
        if (this.map.getLayer(id))
          this.map.setLayoutProperty(id, "visibility", visibility);
      });
      return;
    }

    const vesselMapping = this.getVesselMapping();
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
        if (this.map.getLayer(id))
          this.map.setLayoutProperty(id, "visibility", visibility);
      });
    }
  }

  getVesselMapping() {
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
        if (category === SHIPS && subCategory === "ngo") {
          // Name labels drawn as images while the offline map style is shown.
          mapping.visibility[category][subCategory].point.push("ships.ngo.label");
        }
        if (category === AIRCRAFTS) {
          mapping.visibility[category][subCategory].track.push(
            `${category}.${subCategory}.trackpoints`,
          );
        }
      }
    }
    return mapping;
  }

  destroy() {
    window.removeEventListener("keydown", this.onKeyDown);
    eventBus.off("settings:updated", this.onSettingsUpdated);
    eventBus.off("settings:timezone_changed", this.onTimezoneChanged);

    if (this.currentMarkerManager) this.currentMarkerManager.destroy();
    if (this.playbackManager) this.playbackManager.destroy();
    if (this.trackInspection) this.trackInspection.destroy();
    if (this.contextMenuTools) this.contextMenuTools.destroy();
    if (this.measurementTools) this.measurementTools.destroy();
    if (window.measurementTools === this.measurementTools) {
      delete window.measurementTools;
    }
  }
}
