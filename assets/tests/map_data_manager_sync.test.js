/** @jest-environment jsdom */

import { MapDataManager } from "../js/map_data_manager.js";
import { PositionStore } from "../js/position_store.js";
import { MemoryBackend } from "../js/idb.js";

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
  const map = { getSource: () => null, isStyleLoaded: () => true };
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

test("an empty full snapshot clears cached positions and updates the map", async () => {
  const cachedTrack = { id: "ship-1", type: "ship", name: "Rescue", positions: [[100, 35, 12]] };
  const store = {
    initialTracksPromise: Promise.resolve([cachedTrack]),
    replaceTracks: jest.fn().mockResolvedValue([]),
  };
  const { handlers, manager } = setup(store);

  try {
    await manager.ready;
    await handlers.full_tracks_snapshot({ tracks: [] });
    expect(store.replaceTracks).toHaveBeenCalledWith([]);
    expect(manager.tracksData).toEqual({});
    expect(manager.latestPositionsCache).toEqual({});
    expect(window.requestAnimationFrame).toHaveBeenCalled();
  } finally {
    manager.destroy();
  }
});

test("an unavailable snapshot preserves cached positions until data arrives", async () => {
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
    await handlers.full_tracks_snapshot({ tracks: null });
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

test("track replies and positions received during replacement use the new snapshot", async () => {
  const cached = { id: "ship-1", positions: [[100, 35, 12], [90, 34, 11]] };
  const snapshot = { ...cached, positions: [[100, 35, 12]] };
  const store = new PositionStore("overlapping-replies", {
    openDb: (name) => new MemoryBackend(name),
  });
  await store.saveTrack(cached);
  let finishReplacement;
  const replacement = new Promise((resolve) => { finishReplacement = resolve; });
  const replaceTracks = store.replaceTracks.bind(store);
  jest.spyOn(store, "replaceTracks").mockImplementation(async (tracks) => {
    await replacement;
    return replaceTracks(tracks);
  });
  jest.spyOn(store, "saveTrack");
  jest.spyOn(store, "applyPosition");
  const { handlers, manager } = setup(store);

  try {
    await manager.ready;
    const fullReply = handlers.full_tracks_snapshot({ tracks: [snapshot] });
    await Promise.resolve();
    expect(store.replaceTracks).toHaveBeenCalledWith([snapshot]);

    const viewportReply = handlers.load_tracks({
      tracks: [{ id: cached.id, positions: [[101, 36, 13]] }],
    });
    const positionUpdate = handlers.position_update({
      id: cached.id, timestamp: 102, lat: 37, lon: 14,
    });
    await Promise.resolve();
    expect(store.saveTrack).not.toHaveBeenCalled();
    expect(store.applyPosition).not.toHaveBeenCalled();

    finishReplacement();
    await Promise.all([fullReply, viewportReply, positionUpdate]);
    const positions = [[102, 37, 14], [101, 36, 13], [100, 35, 12]];
    expect(await store.loadTracks()).toEqual([{ ...snapshot, positions }]);
    expect(manager.tracksData[cached.id].positions).toEqual(positions);
  } finally {
    manager.destroy();
  }
});

test("a full snapshot displays only tracks returned by the store", async () => {
  const oldTrack = { id: "ship-1", positions: [[100, 35, 12]] };
  const newTrack = { id: "ship-2", positions: [[101, 36, 13]] };
  const store = {
    initialTracksPromise: Promise.resolve([oldTrack]),
    replaceTracks: jest.fn().mockResolvedValue([newTrack]),
  };
  const { handlers, manager } = setup(store);

  try {
    await manager.ready;
    await handlers.full_tracks_snapshot({ tracks: [newTrack] });
    expect(Object.keys(manager.tracksData)).toEqual(["ship-2"]);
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
