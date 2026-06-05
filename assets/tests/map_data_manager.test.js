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

function buildHook() {
  return {
    handleEvent: jest.fn(),
  };
}

function buildMap() {
  const trackSource = { setData: jest.fn() };
  const positionSource = { setData: jest.fn() };

  return {
    getSource: jest.fn((id) => {
      if (id === "all-tracks") return trackSource;
      if (id === "positions") return positionSource;
      return null;
    }),
    trackSource,
    positionSource,
  };
}

describe("MapDataManager.updateTrackSources", () => {
  beforeEach(() => {
    localStorage.clear();
    jest.clearAllMocks();
    settingsProvider.load();
  });

  it("skips hidden aircraft tracks and positions before pushing source data", () => {
    const hook = buildHook();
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
