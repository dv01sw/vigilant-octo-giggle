/** @jest-environment jsdom */

import { MapDataManager } from "../js/map_data_manager.js";
import { settingsProvider, VISIBILITY } from "../js/settings_provider.js";

const localStorageMock = (() => {
  let store = {};
  return {
    getItem: jest.fn((key) => store[key] || null),
    setItem: jest.fn((key, value) => (store[key] = value.toString())),
    clear: jest.fn(() => (store = {})),
    removeItem: jest.fn((key) => delete store[key]),
  };
})();

Object.defineProperty(window, "localStorage", { value: localStorageMock });

function buildHook(tools = []) {
  return {
    handleEvent: jest.fn(),
    hasTool: (tool) => tools.includes(tool),
    setTracksLoading: jest.fn(),
  };
}

function buildMap() {
  const trackSource = { setData: jest.fn() };
  const positionSource = { setData: jest.fn() };
  const departureCountSource = { setData: jest.fn() };
  const caseRouteDensitySource = { setData: jest.fn() };

  return {
    isStyleLoaded: jest.fn(() => false),
    getSource: jest.fn((id) => {
      if (id === "all-tracks") return trackSource;
      if (id === "positions") return positionSource;
      if (id === "departure-counts") return departureCountSource;
      if (id === "case-route-density") return caseRouteDensitySource;
      return null;
    }),
    trackSource,
    positionSource,
    departureCountSource,
    caseRouteDensitySource,
  };
}

describe("MapDataManager.updateTrackSources", () => {
  beforeEach(() => {
    localStorage.clear();
    jest.clearAllMocks();
    settingsProvider.load();
  });

  it("skips hidden aircraft tracks and positions before pushing source data", () => {
    const hook = buildHook(["live_tracks"]);
    const map = buildMap();
    const manager = new MapDataManager(hook, map);
    const now = Math.floor(Date.now() / 1000);

    settingsProvider.set(`${VISIBILITY}.aircrafts.ngo.point`, false);
    settingsProvider.set(`${VISIBILITY}.aircrafts.ngo.track`, false);

    manager.tracksData = {
      aircraft_hidden: {
        id: "aircraft_hidden",
        type: "aircraft",
        actor: "ngo",
        positions: [
          [now, 10, 20],
          [now - 60, 9, 19],
        ],
        dirty: true,
      },
      ship_visible: {
        id: "ship_visible",
        type: "ship",
        favourite: false,
        positions: [
          [now, 30, 40],
          [now - 60, 29, 39],
        ],
        dirty: true,
      },
    };

    manager.updateTrackSources();

    const trackFeatures = map.trackSource.setData.mock.calls[0][0].features;
    const pointFeatures = map.positionSource.setData.mock.calls[0][0].features;

    expect(trackFeatures).toHaveLength(1);
    expect(trackFeatures[0].properties.id).toBe("ship_visible");
    expect(pointFeatures).toHaveLength(1);
    expect(pointFeatures[0].properties.id).toBe("ship_visible");
  });
});

describe("MapDataManager plugin data", () => {
  it("updates a registered plugin source", () => {
    const hook = buildHook();
    hook.mapExtensions = [{ id: "example", source: "example-source" }];
    const source = { setData: jest.fn() };
    const map = buildMap();
    map.getSource = jest.fn(() => source);
    const manager = new MapDataManager(hook, map);
    const callback = hook.handleEvent.mock.calls.find(([name]) => name === "map_tool_data")[1];
    const geojson = { type: "FeatureCollection", features: [] };

    callback({ id: "example", geojson });

    expect(manager.mapToolData.example).toBe(geojson);
    expect(source.setData).toHaveBeenCalledWith(geojson);
  });
});

describe("MapDataManager initial track loading state", () => {
  beforeEach(() => {
    localStorage.clear();
    jest.clearAllMocks();
    settingsProvider.load();
  });

  it("clears the loading indicator when an empty initial track payload arrives", async () => {
    const hook = buildHook(["live_tracks"]);
    const map = buildMap();
    const manager = new MapDataManager(hook, map);
    const loadTracksHandler = hook.handleEvent.mock.calls.find(
      ([eventName]) => eventName === "load_tracks"
    )[1];

    await loadTracksHandler({ tracks: [] });

    expect(manager.awaitingInitialTracks).toBe(false);
    expect(hook.setTracksLoading).toHaveBeenCalledWith(false);
  });

  it("clears the loading indicator on an empty full snapshot and retries", async () => {
    const hook = buildHook(["live_tracks"]);
    const map = buildMap();
    const manager = new MapDataManager(hook, map);
    const fullTracksHandler = hook.handleEvent.mock.calls.find(
      ([eventName]) => eventName === "full_tracks_snapshot"
    )[1];

    try {
      await fullTracksHandler({ tracks: [] });

      expect(manager.awaitingInitialTracks).toBe(false);
      expect(hook.setTracksLoading).toHaveBeenCalledWith(false);
      expect(manager.fullSyncRetryTimer).not.toBeNull();
    } finally {
      manager.destroy();
    }
  });
});

describe("MapDataManager statistics datasets", () => {
  it("updates each GeoJSON source independently", () => {
    const map = buildMap();
    const manager = new MapDataManager(buildHook(), map);

    manager.syncInitialData({
      departureCounts: JSON.stringify([
        {
          place_id: "zuwara",
          latitude: 32.934,
          longitude: 12.079,
          departure_count: 5,
        },
      ]),
      caseRouteDensity: JSON.stringify([
        { latitude: 35, longitude: 12, case_count: 3 },
      ]),
    });

    expect(map.departureCountSource.setData).toHaveBeenCalledWith(
      expect.objectContaining({
        type: "FeatureCollection",
        features: [
          expect.objectContaining({
            properties: expect.objectContaining({ departure_count: 5 }),
          }),
        ],
      }),
    );
    expect(map.caseRouteDensitySource.setData).toHaveBeenCalledWith(
      expect.objectContaining({
        type: "FeatureCollection",
        features: [
          expect.objectContaining({
            properties: expect.objectContaining({ case_count: 3 }),
          }),
        ],
      }),
    );
  });
});
