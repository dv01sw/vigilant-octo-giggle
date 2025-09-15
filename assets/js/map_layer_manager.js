import { PatternTools } from "./pattern_tools.js";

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
  return tracks.map((track) => ({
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
          coordinates: caseData.positions.map((p) => [p[1], p[0]]),
        },
      });
    }

    // Create Point for each position
    caseData.positions.forEach((pos, index) => {
      features.push({
        type: "Feature",
        properties: {
          type: "case",
          id: caseData.id,
          name: caseData.name,
          timestamp: pos[2],
          is_latest: index === caseData.positions.length - 1,
        },
        geometry: {
          type: "Point",
          coordinates: [pos[1], pos[0]],
        },
      });
    });
  });
  return features;
}

export function addBackgroundLayers(map) {
  /////////////////////////////////
  // BACKGROUND LAYERS ////////////
  /////////////////////////////////
  console.log("Adding BG layers");
  const geoJsonFiles = new Map([
    ["oilAndGasPlatforms", oilAndGasPlatforms],
    ["tunisiaMilArea", tunisiaMilArea],
    ["sarZone", sarZone],
    ["territorialWaters", territorialWaters],
    ["hardLimits", hardLimits],
    ["grid", grid],
  ]);

  geoJsonFiles.forEach((data, file) => {
    let layerType,
      paint = {},
      layout = {};

    map.addSource(file, {
      type: "geojson",
      data: data,
    });

    if (file === "grid") {
      map.addLayer({
        id: "grid-lines",
        type: "line",
        source: "grid",
        filter: ["==", "$type", "LineString"],
        paint: {
          "line-color": "rgb(0, 161, 109)",
          "line-width": 1,
        },
        layout: {
          visibility: window.backgroundLayerStates.grid,
        },
      });
      map.addLayer({
        id: "grid-points",
        type: "symbol",
        source: "grid",
        filter: ["==", "$type", "Point"],
        layout: {
          "text-field": ["get", "name"],
          "text-size": 12,
          "text-allow-overlap": true,
          visibility: window.backgroundLayerStates.grid,
        },
        paint: {
          "text-color": "#3c7d4d",
        },
      });
      return;
    }

    if (file.includes("oilAndGasPlatforms")) {
      layerType = "symbol";
      layout = {
        "icon-image": "tower-fire",
        "icon-size": 0.7,
        "icon-allow-overlap": true,
      };
      paint = {
        "icon-color": "#418041",
      };
    } else if (file.includes("hardLimits")) {
      layerType = "line";
      paint = {
        "line-color": "#ff0000",
        "line-width": 1.2,
      };
    } else if (file.includes("sarZone") || file.includes("territorialWaters")) {
      layerType = "line";
      paint = {
        "line-color": file.includes("sarZone") ? "#8a1d41" : "#0022ee",
        "line-width": 1.2,
        "line-opacity": 0.6,
      };
    } else {
      layerType = "fill";
      paint = {
        "fill-color": file.includes("tunisiaMilArea") ? "#fc8c03" : "#000000",
        "fill-opacity": 0.3,
      };
    }

    let visibility = "visible";
    if (file.includes("oilAndGasPlatforms")) {
      visibility = window.backgroundLayerStates.oilAndGasPlatforms;
    } else if (file.includes("sarZone") || file.includes("tunisiaMilArea")) {
      visibility = window.backgroundLayerStates.sarAndMilitary;
    } else if (file.includes("territorialWaters")) {
      visibility = window.backgroundLayerStates.territorialWaters;
    } else if (file.includes("hardLimits")) {
      visibility = window.backgroundLayerStates.hardLimits;
    }
    layout.visibility = visibility;

    map.addLayer({
      id: file,
      type: layerType,
      source: file,
      paint: paint,
      layout: layout,
    });

    // Apply pattern to military area
    if (file.includes("tunisiaMilArea")) {
      PatternTools.applyMilitaryPattern(map);
    }
  });
}

export function addVesselLayers(map) {
  /////////////////////////////////
  // VESSEL TRACKS  ///////////////
  /////////////////////////////////

  // Define colors for different track types
  const trackColors = {
    aircraft: "#1d4b96",
    ship: "#f2f7b2",
    airborne: "#f55f14",
    airborne_dots: "#ff4000",
    favShip: "#ffee03",
  };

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

  const shipTrackVisibility =
    window.layerStates.ship === 0 ? "visible" : "none";
  const shipPosVisibility = window.layerStates.ship !== 2 ? "visible" : "none";
  const aircraftTrackVisibility =
    window.layerStates.aircraft === 0 ? "visible" : "none";
  const aircraftPosVisibility =
    window.layerStates.aircraft !== 2 ? "visible" : "none";

  // Create separate track layers for aircraft, favourite ships, and normal ships

  map.addLayer({
    id: "tracks-ships",
    type: "line",
    source: "all-tracks",
    filter: [
      "all",
      ["==", ["get", "type"], "ship"],
      ["!=", ["get", "favourite"], true],
    ],
    layout: {
      visibility: shipTrackVisibility,
    },
    paint: {
      "line-color": trackColors.ship,
      "line-width": 2,
      "line-opacity": 0.3,
    },
  });

  map.addLayer({
    id: "positions-ships",
    type: "symbol",
    source: "positions",
    filter: [
      "all",
      ["==", ["get", "type"], "ship"],
      ["!=", ["get", "favourite"], true],
    ],
    minzoom: 0,
    layout: {
      "icon-image": "triangle_light",
      "icon-size": 0.5,
      "icon-rotate": ["get", "course"],
      visibility: shipPosVisibility,
    },
    paint: {
      "icon-color": trackColors.ship,
      "icon-opacity": 0.7,
    },
  });

  map.addLayer({
    id: "tracks-favships",
    type: "line",
    source: "all-tracks",
    filter: [
      "all",
      ["==", ["get", "type"], "ship"],
      ["==", ["get", "favourite"], true],
    ],
    layout: {
      visibility: shipTrackVisibility,
    },
    paint: {
      "line-color": trackColors.favShip,
      "line-width": 2,
      "line-opacity": 0.9,
    },
  });

  map.addLayer({
    id: "positions-favships",
    type: "symbol",
    source: "positions",
    filter: [
      "all",
      ["==", ["get", "type"], "ship"],
      ["==", ["get", "favourite"], true],
    ],
    minzoom: 0,
    layout: {
      "icon-image": "triangle_yellow",
      "icon-size": 0.8,
      "icon-rotate": ["get", "course"],
      "icon-allow-overlap": true,
      visibility: shipPosVisibility,
    },
    paint: {
      "icon-color": trackColors.favShip,
      "icon-opacity": 1,
      "icon-halo-color": "#ffffff",
      "icon-halo-width": 2,
      "icon-halo-blur": 1,
    },
  });

  map.addLayer({
    id: "tracks-aircraft",
    type: "line",
    source: "all-tracks",
    filter: [
      "all",
      ["==", ["get", "type"], "aircraft"],
      ["!=", ["get", "actor"], "ngo"],
    ],
    layout: {
      visibility: aircraftTrackVisibility,
    },
    paint: {
      "line-color": trackColors.aircraft,
      "line-width": 2,
      "line-opacity": 0.4,
    },
  });

  map.addLayer({
    id: "points-aircraft",
    type: "circle",
    source: "all-tracks",
    filter: [
      "all",
      ["==", ["get", "type"], "aircraft"],
      ["!=", ["get", "actor"], "ngo"],
    ],
    minzoom: 8,
    layout: {
      visibility: aircraftTrackVisibility,
    },
    paint: {
      "circle-radius": [
        "interpolate",
        ["linear"],
        ["zoom"],
        8, // At zoom level 8
        2, // Radius 2
        12, // At zoom level 12
        4, // Radius 4
      ],
      "circle-color": trackColors.aircraft,
      "circle-opacity": 0.4,
    },
  });

  map.addLayer({
    id: "tracks-airborne",
    type: "line",
    source: "all-tracks",
    filter: [
      "all",
      ["==", ["get", "type"], "aircraft"],
      ["==", ["get", "actor"], "ngo"],
    ],
    layout: {
      visibility: aircraftTrackVisibility,
    },
    paint: {
      "line-color": trackColors.airborne,
      "line-width": 2,
      "line-opacity": 0.9,
    },
  });

  map.addLayer({
    id: "points-airborne",
    type: "circle",
    source: "all-tracks",
    filter: [
      "all",
      ["==", ["get", "type"], "aircraft"],
      ["==", ["get", "actor"], "ngo"],
    ],
    minzoom: 8,
    layout: {
      visibility: aircraftTrackVisibility,
    },
    paint: {
      "circle-radius": [
        "interpolate",
        ["linear"],
        ["zoom"],
        8, // At zoom level 8
        2, // Radius 2
        12, // At zoom level 12
        4, // Radius 4
      ],
      "circle-color": trackColors.airborne_dots,
      "circle-opacity": 1,
    },
  });

  /////////////////////////////////
  // VESSEL MARKERS  //////////////
  /////////////////////////////////

  // Create separate position layers for aircraft, favourite ships, and normal ships
  map.addLayer({
    id: "positions-aircraft",
    type: "symbol",
    source: "positions",
    filter: [
      "all",
      ["==", ["get", "type"], "aircraft"],
      ["!=", ["get", "actor"], "ngo"],
    ],
    minzoom: 0,
    layout: {
      "icon-image": "airplane_blue",
      "icon-size": 0.8,
      "icon-rotate": ["get", "course"],
      "icon-allow-overlap": true,
      visibility: aircraftPosVisibility,
    },
  });

  map.addLayer({
    id: "positions-airborne",
    type: "symbol",
    source: "positions",
    filter: [
      "all",
      ["==", ["get", "type"], "aircraft"],
      ["==", ["get", "actor"], "ngo"],
    ],
    minzoom: 0,
    layout: {
      "icon-image": "airplane_orange",
      "icon-size": 0.8,
      "icon-rotate": ["get", "course"],
      "icon-allow-overlap": true,
      visibility: aircraftPosVisibility,
    },
  });
}

export function addCaseLayers(map, caseFeatures) {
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

  map.addLayer({
    id: "case-tracks",
    type: "line",
    source: "cases",
    filter: ["==", ["get", "type"], "case-track"],
    paint: {
      "line-color": "#d900ff",
      "line-width": 2,
      "line-opacity": 0.5,
    },
  });

  map.addLayer({
    id: "cases",
    type: "circle",
    source: "cases",
    paint: {
      "circle-radius": ["case", ["==", ["get", "is_latest"], true], 6, 5],
      "circle-color": [
        "case",
        ["==", ["get", "is_latest"], true],
        "#d900ff",
        "#a67fad",
      ],
      "circle-opacity": 1,
      "circle-stroke-width": 2,
      "circle-stroke-color": "#ffffff",
    },
  });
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
