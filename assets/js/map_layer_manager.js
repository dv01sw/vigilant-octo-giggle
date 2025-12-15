import { PatternTools } from "./pattern_tools.js";
import { getLayerStyles } from "./map_layer_styles.js";

const LAYER_VISIBILITY_KEY = "layer_visibility_settings";

function saveLayerVisibility() {
  const settings = {
    vesselTypes: window.layerStates,
    backgroundLayers: window.backgroundLayerStates,
  };
  localStorage.setItem(LAYER_VISIBILITY_KEY, JSON.stringify(settings));
}

export function loadLayerVisibility() {
  const savedSettings = localStorage.getItem(LAYER_VISIBILITY_KEY);

  const defaultBackgroundStates = {
    oilAndGasPlatforms: "visible",
    sarAndMilitary: "visible",
    territorialWaters: "visible",
    hardLimits: "none",
    grid: "none",
  };

  if (savedSettings) {
    const settings = JSON.parse(savedSettings);
    window.layerStates = settings.vesselTypes || { aircraft: 0, ship: 0 };
    window.backgroundLayerStates = Object.assign(
      {},
      defaultBackgroundStates,
      settings.backgroundLayers,
    );
  } else {
    // Default states
    window.layerStates = { aircraft: 0, ship: 0 };
    window.backgroundLayerStates = defaultBackgroundStates;
  }
}

import sarZone from "../map_data/sarZone.json";
import oilAndGasPlatforms from "../map_data/oilAndGasPlatforms.json";
import territorialWaters from "../map_data/territorialWaters.json";
import tunisiaMilArea from "../map_data/tunisiaMilArea.json";

export function tracksToFeatures(tracks) {
  return Object.values(tracks).map((track) => ({
    type: "Feature",
    properties: {
      id: track.id,
      type: track.type,
      actor: track.actor,
      favourite: track.favourite,
    },
    geometry: {
      type: "LineString",
      coordinates: track.positions.map((pos) => [pos[2], pos[1]]),
    },
  }));
}

export function latestPositionsToFeatures(latestPositions) {
  return latestPositions.map((pos) => ({
    type: "Feature",
    properties: {
      type: pos.type,
      id: pos.id,
      name: pos.name,
      timestamp: pos.timestamp,
      course: pos.course || 0,
      speed: pos.speed,
      actor: pos.actor,
      favourite: pos.favourite || false,
    },
    geometry: {
      type: "Point",
      coordinates: [pos.lon, pos.lat],
    },
  }));
}

export function casePositionsToFeatures(casePositions) {
  const features = [];
  casePositions.forEach((caseData) => {
    // Create LineString for the case track
    if (caseData.positions.length > 1) {
      features.push({
        type: "Feature",
        properties: {
          id: caseData.id,
          type: "case-track",
        },
        geometry: {
          type: "LineString",
          coordinates: caseData.positions.map((p) => [p[2], p[1]]),
        },
      });
    }

    // Remove year patterns (like "-2025") from the name
    const shortName = caseData.name
      ? caseData.name.replace(/-\d{4}$/, "")
      : caseData.name;

    // Create Point for each position
    caseData.positions.forEach((pos, index) => {
      const isLatest = index === caseData.positions.length - 1;
      features.push({
        type: "Feature",
        properties: {
          type: "case",
          id: caseData.id,
          name: caseData.name,
          short_name: isLatest ? shortName : null,
          timestamp: pos[0],
          is_latest: isLatest,
        },
        geometry: {
          type: "Point",
          coordinates: [pos[2], pos[1]],
        },
      });
    });
  });
  return features;
}

export function addBackgroundLayers(map, isDark) {
  /////////////////////////////////
  // BACKGROUND LAYERS ////////////
  /////////////////////////////////
  console.log("Adding BG layers");
  const geoJsonSources = {
    oilAndGasPlatforms,
    tunisiaMilArea,
    sarZone,
    territorialWaters,
  };

  Object.entries(geoJsonSources).forEach(([id, data]) => {
    map.addSource(id, {
      type: "geojson",
      data: data,
    });
  });

  const { backgroundLayers } = getLayerStyles(isDark, window.layerStates);

  backgroundLayers.forEach((layer) => {
    const { visibilityKey, pattern, ...layerConfig } = layer;
    layerConfig.layout = layerConfig.layout || {};
    layerConfig.layout.visibility =
      window.backgroundLayerStates[visibilityKey] || "visible";
    map.addLayer(layerConfig);
    if (pattern) {
      PatternTools.applyMilitaryPattern(map);
    }
  });
}

export function addVesselLayers(map, isDark) {
  /////////////////////////////////
  // VESSEL TRACKS  ///////////////
  /////////////////////////////////

  map.addSource("all-tracks", {
    type: "geojson",
    data: {
      type: "FeatureCollection",
      features: tracksToFeatures([]),
    },
  });

  map.addSource("positions", {
    type: "geojson",
    data: {
      type: "FeatureCollection",
      features: latestPositionsToFeatures([]),
    },
  });

  const { vesselLayers } = getLayerStyles(isDark, window.layerStates);
  vesselLayers.forEach((layer) => map.addLayer(layer));
}

export function addCaseLayers(map, caseFeatures, isDark) {
  /////////////////////////////////
  // CASE MARKERS  ////////////////
  /////////////////////////////////

  map.addSource("cases", {
    type: "geojson",
    data: {
      type: "FeatureCollection",
      features: caseFeatures,
    },
  });

  const { caseLayers } = getLayerStyles(isDark, window.layerStates);
  caseLayers.forEach((layer) => map.addLayer(layer));
}

function getVesselTypeLayerLabel(layer, state) {
  const layerName = layer.charAt(0).toUpperCase() + layer.slice(1) + "s";
  const stateMap = {
    0: "Shown",
    1: "Latest only",
    2: "Hidden",
  };
  return `${layerName}: ${stateMap[state]}`;
}

export function toggleVesselTypeLayers(layer, buttonEl) {
  // Tri-state toggle for types: independent per type
  window.layerStates = window.layerStates || { aircraft: 0, ship: 0 };
  window.layerStates[layer] = (window.layerStates[layer] + 1) % 3;
  saveLayerVisibility();
  const states = window.layerStates;
  const map = window.map;

  // Track layers are visible only in state 0 (Show)
  const trackVisibility = states[layer] === 0 ? "visible" : "none";
  const trackLayerIds =
    layer === "aircraft"
      ? [
          "tracks-aircraft",
          "tracks-airborne",
          "points-aircraft",
          "points-airborne",
        ]
      : ["tracks-ships", "tracks-favships"];
  trackLayerIds.forEach((id) =>
    map.setLayoutProperty(id, "visibility", trackVisibility),
  );

  // Position layers are visible in state 0 (Show) and 1 (Latest only)
  const posLayerIds =
    layer === "aircraft"
      ? ["positions-aircraft", "positions-airborne"]
      : ["positions-ships", "positions-favships"];
  const posVisibility = states[layer] !== 2 ? "visible" : "none";
  posLayerIds.forEach((id) =>
    map.setLayoutProperty(id, "visibility", posVisibility),
  );
  // Update this button's label
  buttonEl.querySelector("span:last-child").textContent =
    getVesselTypeLayerLabel(layer, states[layer]);
}

export function toggleBackgroundLayer(layer, buttonEl) {
  const newVisibility =
    window.backgroundLayerStates[layer] === "visible" ? "none" : "visible";
  window.backgroundLayerStates[layer] = newVisibility;
  saveLayerVisibility();

  let layerIds = [];
  switch (layer) {
    case "oilAndGasPlatforms":
      layerIds = ["oilAndGasPlatforms"];
      break;
    case "sarAndMilitary":
      layerIds = ["sarZone", "tunisiaMilArea"];
      break;
    case "territorialWaters":
      layerIds = ["territorialWaters"];
      break;
    case "hardLimits":
      layerIds = ["hardLimits"];
      break;
    case "grid":
      layerIds = ["grid-lines", "grid-points"];
      break;
  }
  if (window.map) {
    layerIds.forEach((id) => {
      if (window.map.getLayer(id)) {
        window.map.setLayoutProperty(id, "visibility", newVisibility);
      }
    });
  }
  buttonEl.classList.toggle("bg-blue-100", newVisibility === "visible");
}

export function initializeLayerTogglesUI() {
  // Vessel type toggles
  document
    .querySelectorAll('[phx-hook="LayerToggle"][phx-value-layer]')
    .forEach((el) => {
      const layer = el.getAttribute("phx-value-layer");
      if (["aircraft", "ship"].includes(layer)) {
        const state = window.layerStates[layer];
        el.querySelector("span:last-child").textContent =
          getVesselTypeLayerLabel(layer, state);
      } else if (Object.hasOwn(window.backgroundLayerStates, layer)) {
        // Background layer toggles
        const visibility = window.backgroundLayerStates[layer];
        el.classList.toggle("bg-blue-100", visibility === "visible");
      }
    });
}
