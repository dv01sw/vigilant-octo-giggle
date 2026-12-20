/** @jest-environment jsdom */

import { MapDataManager } from "../js/map_data_manager.js";

function setup(store, hookExtras = {}) {
  const handlers = {};
  const hook = {
    handleEvent: (name, callback) => { handlers[name] = callback; },
    hasTool: (tool) => tool === "live_tracks",
    setTracksLoading: jest.fn(),
    socketReady: true,
    pushIfConnected: jest.fn(),
    ...hookExtras,
  };
  const map = { getSource: () => null };
  const manager = new MapDataManager(hook, map, store);
  return { handlers, hook, manager };
}

let originalAnimationFrame;
beforeEach(() => {
  originalAnimationFrame = window.requestAnimationFrame;
  window.requestAnimationFrame = jest.fn();
});
afterEach(() => {
  window.requestAnimationFrame = originalAnimationFrame;
  jest.useRealTimers();
});

test("an empty reconnect snapshot preserves cached positions until data arrives", async () => {
  jest.useFakeTimers();
  const cachedTrack = { id: "ship-1", type: "ship", name: "Rescue", positions: [[100, 35, 12]] };
  const store = {
    initialTracksPromise: Promise.resolve([cachedTrack]),
    replaceTracks: jest.fn().mockResolvedValue(),
  };
  const { handlers, hook, manager } = setup(store);

  try {
    await manager.ready;
    expect(hook.setTracksLoading).toHaveBeenCalledWith(false);
    await handlers.full_tracks_snapshot({ tracks: [] });
    expect(manager.tracksData["ship-1"].positions).toEqual([[100, 35, 12]]);
    expect(store.replaceTracks).not.toHaveBeenCalled();
    expect(manager.fullSyncRetryTimer).not.toBeNull();

    jest.advanceTimersByTime(5000);
    expect(hook.pushIfConnected).toHaveBeenCalledWith("request_full_tracks", {});

    const freshTrack = { ...cachedTrack, positions: [[101, 36, 13]] };
    await handlers.full_tracks_snapshot({ tracks: [freshTrack] });
    expect(store.replaceTracks).toHaveBeenCalledWith([freshTrack]);
    expect(manager.tracksData["ship-1"].positions).toEqual([[101, 36, 13]]);
    expect(manager.fullSyncRetryTimer).toBeNull();
  } finally {
    manager.destroy();
  }
});

test("a partial reconnect snapshot displays the tracks retained by the store", async () => {
  const oldTrack = { id: "ship-1", positions: [[100, 35, 12]] };
  const newTrack = { id: "ship-2", positions: [[101, 36, 13]] };
  const store = {
    initialTracksPromise: Promise.resolve([oldTrack]),
    replaceTracks: jest.fn().mockResolvedValue([oldTrack, newTrack]),
  };
  const { handlers, manager } = setup(store);

  try {
    await manager.ready;
    await handlers.full_tracks_snapshot({ tracks: [newTrack] });
    expect(Object.keys(manager.tracksData).sort()).toEqual(["ship-1", "ship-2"]);
    expect(store.replaceTracks).toHaveBeenCalledWith([newTrack]);
  } finally {
    manager.destroy();
  }
});

test("track updates merge with cached positions and are persisted", async () => {
  const cached = { id: "ship-1", positions: [[100, 35, 12]] };
  const store = {
    initialTracksPromise: Promise.resolve([cached]),
    saveTrack: jest.fn().mockResolvedValue(),
    applyPosition: jest.fn().mockResolvedValue(),
  };
  const { handlers, manager } = setup(store);

  try {
    await handlers.track_update({ track: { id: "ship-1", positions: [[102, 35, 13]] } });
    expect(manager.tracksData["ship-1"].positions).toEqual([[102, 35, 13], [100, 35, 12]]);
    expect(store.saveTrack).toHaveBeenCalledTimes(1);

    // Positions outside the visible grids are stored but not drawn.
    const hidden = { id: "ship-1", timestamp: 103, lat: 1, lon: 1, grid: "1,1" };
    manager.hook.loadedGrids = new Set(["0,0"]);
    await handlers.position_update(hidden);
    expect(store.applyPosition).toHaveBeenCalledWith(hidden);
    expect(manager.tracksData["ship-1"].positions).toHaveLength(2);

    await handlers.position_update({ id: "ship-1", timestamp: 101, lat: 2, lon: 2, grid: "0,0" });
    expect(manager.tracksData["ship-1"].positions.map(([ts]) => ts)).toEqual([102, 101, 100]);
  } finally {
    manager.destroy();
  }
});
