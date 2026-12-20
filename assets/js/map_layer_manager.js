import { eventBus } from "./event_bus.js";
import { PatternTools } from "./pattern_tools.js";
import {
  getLayerStyles,
  getStatisticsLayerStyles,
} from "./map_layer_styles.js";
import {
  settingsProvider,
  VISIBILITY,
  BACKGROUND,
  AIRCRAFTS,
  SHIPS,
} from "./settings_provider.js";
import { VESSEL_LAYER_STATES } from "./constants.js";
import { withoutText, offlineShipLabelLayer } from "./offline_map.js";

import sarZone from "../map_data/sarZone.json";
import oilAndGasPlatforms from "../map_data/oilAndGasPlatforms.json";
import territorialWaters from "../map_data/territorialWaters.json";
import tunisiaMilArea from "../map_data/tunisiaMilArea.json";

export function tracksToFeatures(tracks, options = {}) {
  const { startTime, endTime } = options;

  const settings = settingsProvider.get();
  const now = Math.floor(Date.now() / 1000);

  return Object.values(tracks)
    .map((track) => {
      let effectiveStartTime = startTime;
      let trackWindowHours;

      if (effectiveStartTime === undefined) {
        const vis = settings[VISIBILITY];

        if (track.type === "aircraft") {
          const aircraftSettings = vis[AIRCRAFTS];
          const category =
            aircraftSettings[track.actor] || aircraftSettings.other;
          trackWindowHours = category.trackWindow;
        } else if (track.type === "ship") {
          const shipSettings = vis[SHIPS];
          const category = track.favourite
            ? shipSettings.ngo
            : shipSettings.other;
          trackWindowHours = category.trackWindow;
        }

        if (trackWindowHours) {
          effectiveStartTime = now - trackWindowHours * 3600;
        }
      }

      // Check cache validity:
      // 1. Track is not dirty
      // 2. Start time hasn't changed (or trackWindow is the same)
      // 3. End time hasn't changed
      const cacheValid =
        !track.dirty &&
        track.featureCache &&
        track.cacheStartTime === effectiveStartTime &&
        track.cacheEndTime === endTime;

      if (cacheValid) {
        return track.featureCache;
      }

      // Optimize filtering: positions are sorted descending by timestamp
      let filteredPositions;
      if (endTime === undefined && effectiveStartTime !== undefined) {
        // Find the index of the first position older than effectiveStartTime
        const breakIndex = track.positions.findIndex(
          (pos) => pos[0] < effectiveStartTime,
        );
        filteredPositions =
          breakIndex === -1
            ? track.positions
            : track.positions.slice(0, breakIndex);
      } else {
        filteredPositions = track.positions.filter((pos) => {
          const timestamp = pos[0];
          const afterStart =
            effectiveStartTime === undefined || timestamp >= effectiveStartTime;
          const beforeEnd = endTime === undefined || timestamp <= endTime;
          return afterStart && beforeEnd;
        });
      }

      // A LineString requires at least two points.
      if (filteredPositions.length < 2) {
        track.featureCache = null;
        track.cacheStartTime = effectiveStartTime;
        track.cacheEndTime = endTime;
        return null;
      }

      const feature = {
        type: "Feature",
        properties: {
          id: track.id,
          type: track.type,
          actor: track.actor,
          favourite: track.favourite,
        },
        geometry: {
          type: "LineString",
          coordinates: filteredPositions.map((pos) => [pos[2], pos[1]]),
        },
      };

      // Cache the result
      track.featureCache = feature;
      track.cacheStartTime = effectiveStartTime;
      track.cacheEndTime = endTime;

      return feature;
    })
    .filter((feature) => feature !== null);
}

export function latestPositionsToFeatures(latestPositions) {
  return latestPositions.map((pos) => ({
    type: "Feature",
    properties: {
      type: pos.type,
      id: pos.id,
      name: pos.name,
      displayName: pos.name || String(pos.id),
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
    const showLabel = caseData.show_label !== false;
    const color = caseData.color || null;
    const shape = caseData.shape || "●";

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
          short_name: isLatest && showLabel ? shortName : null,
          timestamp: pos[0],
          position_type:
            pos[3] || caseData.position_types?.[pos[0]] || null,
          is_latest: isLatest,
          color,
          shape,
          show_label: showLabel,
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

export function departureCountsToFeatures(departureCounts) {
  const validCounts = departureCounts.filter(
    (place) =>
      Number.isFinite(place.longitude) &&
      Number.isFinite(place.latitude) &&
      place.departure_count > 0,
  );
  const maxCount = Math.max(
    1,
    ...validCounts.map((place) => place.departure_count),
  );

  return validCounts.map((place) => ({
    type: "Feature",
    properties: {
      place_id: place.place_id,
      name: place.name,
      country: place.country,
      departure_count: place.departure_count,
      relative_size: Math.sqrt(place.departure_count / maxCount),
    },
    geometry: {
      type: "Point",
      coordinates: [place.longitude, place.latitude],
    },
  }));
}

export function caseRouteDensityToFeatures(caseRouteDensity) {
  const validCells = caseRouteDensity.filter(
    (cell) =>
      Number.isFinite(cell.longitude) &&
      Number.isFinite(cell.latitude) &&
      cell.case_count > 0,
  );
  const maxCount = Math.max(1, ...validCells.map((cell) => cell.case_count));

  return validCells.map((cell) => ({
    type: "Feature",
    properties: {
      case_count: cell.case_count,
      density_weight: cell.case_count / maxCount,
    },
    geometry: {
      type: "Point",
      coordinates: [cell.longitude, cell.latitude],
    },
  }));
}

export function addCaseRouteDensityLayers(map, caseRouteDensity, isDark) {
  map.addSource("case-route-density", {
    type: "geojson",
    data: {
      type: "FeatureCollection",
      features: caseRouteDensityToFeatures(caseRouteDensity),
    },
  });

  const { caseRouteDensityLayer } = getStatisticsLayerStyles(isDark);
  map.addLayer(caseRouteDensityLayer);
}

export function addDepartureCountLayers(map, departureCounts, isDark) {
  map.addSource("departure-counts", {
    type: "geojson",
    data: {
      type: "FeatureCollection",
      features: departureCountsToFeatures(departureCounts),
    },
  });

  const { departureCountLayers } = getStatisticsLayerStyles(isDark);
  departureCountLayers.forEach((layer) => map.addLayer(layer));
}

export function addBackgroundLayers(map, isDark, extensions = []) {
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

  extensions.forEach((extension) => {
    map.addSource(extension.source, { type: "geojson", data: extension.data });
  });
  const { backgroundLayers } = getLayerStyles(isDark);
  extensions.forEach((extension) => {
    const layers = isDark ? extension.layers_dark : extension.layers_light;
    backgroundLayers.push(...layers.map((layer) => ({ ...layer, visibilityKey: extension.id })));
  });

  backgroundLayers.forEach((layer) => {
    const { visibilityKey, pattern, ...layerConfig } = layer;
    layerConfig.layout = layerConfig.layout || {};
    layerConfig.layout.visibility = settingsProvider.get().visibility
      .background[visibilityKey]
      ? "visible"
      : "none";
    map.addLayer(layerConfig);
    if (pattern) {
      PatternTools.applyMilitaryPattern(map);
    }
  });
}

export function addVesselLayers(map, isDark, isOffline = false) {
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

  const { vesselLayers } = getLayerStyles(isDark);
  vesselLayers.forEach((layer) => map.addLayer(isOffline ? withoutText(layer) : layer));
  if (isOffline) map.addLayer(offlineShipLabelLayer());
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

  const { caseLayers } = getLayerStyles(isDark);
  caseLayers.forEach((layer) => map.addLayer(layer));
}

function getVesselTypeLayerLabel(layer, state) {
  const layerName = layer === "aircraft" ? "Aircraft" : "Ships";
  return `${layerName}: ${VESSEL_LAYER_STATES[state]}`;
}

export function toggleVesselTypeLayers(layer, buttonEl) {
  const isAircraft = layer === "aircraft";

  const categoryKey = isAircraft ? AIRCRAFTS : SHIPS;

  // Determine current state from a representative sub-category.
  const settings = settingsProvider.get();
  const categorySettings = settings.visibility[categoryKey];
  const subKeys = Object.keys(categorySettings);
  const representative = categorySettings[subKeys[0]];

  const posVisible = representative.point;
  const trackVisible = representative.track;

  let currentState;
  if (posVisible && trackVisible) {
    currentState = 0; // Shown
  } else if (posVisible && !trackVisible) {
    currentState = 1; // Latest only
  } else {
    currentState = 2; // Hidden
  }

  const nextState = (currentState + 1) % 3;

  const showPositions = nextState < 2;
  const showTracks = nextState < 1;

  // Update all sub-categories since we only have one button per type.
  subKeys.forEach((key) => {
    settingsProvider.set(
      `${VISIBILITY}.${categoryKey}.${key}.point`,
      showPositions,
    );
    settingsProvider.set(
      `${VISIBILITY}.${categoryKey}.${key}.track`,
      showTracks,
    );
  });
  // The map layers will be updated by a listener on 'settings:changed'.

  // Update this button's label
  buttonEl.querySelector("span:last-child").textContent =
    getVesselTypeLayerLabel(layer, nextState);
  eventBus.dispatch("quick-toggle:changed");
}

export function toggleBackgroundLayer(layer, buttonEl) {
  const key = `${VISIBILITY}.${BACKGROUND}.${layer}`;
  const currentVisibility = settingsProvider.get().visibility.background[layer];
  const newVisibility = !currentVisibility;
  settingsProvider.set(key, newVisibility);
  // Layer visibility is updated by a listener.
  // We just update the button UI here.
  buttonEl.classList.toggle("bg-blue-100", newVisibility);
}

export function initializeLayerTogglesUI() {
  // Vessel type toggles
  document
    .querySelectorAll('[phx-hook="LayerToggle"][phx-value-layer]')
    .forEach((el) => {
      const layer = el.getAttribute("phx-value-layer");
      if (["aircraft", "ship"].includes(layer)) {
        const isAircraft = layer === "aircraft";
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

        el.querySelector("span:last-child").textContent =
          getVesselTypeLayerLabel(layer, state);
      } else if (
        settingsProvider.get().visibility.background[layer] !== undefined
      ) {
        // Background layer toggles
        const visibility = settingsProvider.get().visibility.background[layer];
        el.classList.toggle("bg-blue-100", visibility);
      }
    });
}

export function calculateVisibleGrids(bounds, loadedGrids) {
  const sw = bounds.getSouthWest();
  const ne = bounds.getNorthEast();

  const minLat = Math.floor((sw.lat + 90) / 4);
  const maxLat = Math.floor((ne.lat + 90) / 4);
  const minLon = Math.floor((sw.lng + 180) / 4);
  const maxLon = Math.floor((ne.lng + 180) / 4);

  const currentGrids = new Set();
  const newGrids = [];

  for (let lat = minLat; lat <= maxLat; lat++) {
    for (let lon = minLon; lon <= maxLon; lon++) {
      const gridKey = `${lat},${lon}`;
      currentGrids.add(gridKey);
      if (!loadedGrids.has(gridKey)) {
        newGrids.push(gridKey);
      }
    }
  }

  return { newGrids, currentGrids };
}
