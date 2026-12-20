/** @jest-environment jsdom */

import { PositionStore, mergeTrack, STATUS_EVENT } from "../js/position_store.js";
import { MemoryBackend } from "../js/idb.js";

const openDb = (name) => new MemoryBackend(name);
const newStore = (userId = "user-1") => new PositionStore(userId, { openDb });

beforeEach(() => {
  localStorage.clear();
  MemoryBackend.databases.clear();
});

test("keeps cached positions and tracks when a reconnect snapshot is partial", async () => {
  const store = newStore();
  await store.loadTracks();
  store.setConnected(true);

  const ship = { id: "ship-1", type: "ship", positions: [[10, 1, 2]] };
  const aircraft = { id: "plane-1", type: "aircraft", positions: [[10, 3, 4]] };
  await store.replaceTracks([ship, aircraft]);
  expect(store.status()).toMatchObject({
    state: "up to date", tracks: 2, positions: 2, connected: true,
  });
  expect(store.status().lastSync).toBeTruthy();

  await store.applyPosition({ id: ship.id, timestamp: 11, lat: 1, lon: 2 });
  await store.applyPosition({ id: ship.id, timestamp: 11, lat: 1, lon: 2 });
  expect(store.status().positions).toBe(3);

  const reopened = newStore();
  expect((await reopened.loadTracks()).length).toBe(2);
  expect(reopened.status()).toMatchObject({ positions: 3, state: "offline" });
  expect(reopened.status().lastSync).toBe(store.status().lastSync);
  expect(reopened.status().lastIncrementalAt).toBeTruthy();

  await reopened.replaceTracks([{ ...ship, positions: [[12, 5, 6]] }]);
  const afterSync = await reopened.loadTracks();
  expect(afterSync.map((track) => track.id).sort()).toEqual(["plane-1", "ship-1"]);
  expect(afterSync.find((track) => track.id === "ship-1").positions).toEqual([
    [12, 5, 6], [11, 1, 2], [10, 1, 2],
  ]);
  expect(reopened.status()).toMatchObject({ tracks: 2, positions: 4 });

  await reopened.saveTrack({ ...ship, positions: [[13, 7, 8]] });
  expect((await newStore().loadTracks()).find((track) => track.id === "ship-1").positions)
    .toHaveLength(4);

  await reopened.applyPosition({
    id: "new-ship", type: "ship", timestamp: 12, lat: 5, lon: 6,
  });
  expect(reopened.status()).toMatchObject({ tracks: 3, positions: 6 });
});

test("inserts out-of-order positions by timestamp", async () => {
  const store = newStore();
  await store.loadTracks();
  await store.saveTrack({ id: 7, type: "ship", positions: [[30, 0, 0], [10, 0, 0]] });
  await store.applyPosition({ id: 7, timestamp: 20, lat: 1, lon: 1 });
  await store.applyPosition({ id: 7, timestamp: 5, lat: 2, lon: 2 });
  const [track] = await store.loadTracks();
  expect(track.positions.map(([ts]) => ts)).toEqual([30, 20, 10, 5]);
});

test("reports storage errors in its status and keeps working", async () => {
  const store = newStore();
  await store.loadTracks();
  store.db.put = jest.fn().mockRejectedValueOnce(new Error("quota exceeded"));
  const events = [];
  window.addEventListener(STATUS_EVENT, ({ detail }) => events.push(detail));

  await expect(store.saveTrack({ id: "a", positions: [[1, 0, 0]] })).rejects.toThrow("quota");
  await store.queue;
  expect(store.status()).toMatchObject({ state: "error", error: "quota exceeded" });
  expect(events.at(-1).state).toBe("error");
});

test("clearAll deletes every database that was opened", async () => {
  newStore("user-1");
  newStore("user-2");
  const deleteDb = jest.fn().mockResolvedValue();
  await PositionStore.clearAll({ deleteDb });
  expect(deleteDb.mock.calls.map(([name]) => name).sort()).toEqual([
    "ccm-positions-user-1", "ccm-positions-user-2",
  ]);
  expect(localStorage.getItem("ccm-position-databases")).toBeNull();
});

test("mergeTrack drops render-only fields and deduplicates positions", () => {
  const merged = mergeTrack(
    { id: 1, name: "old", positions: [[1, 0, 0]], dirty: true },
    { id: 1, name: "new", positions: [[2, 0, 0], [1, 0, 0]], featureCache: {} },
  );
  expect(merged).toEqual({ id: 1, name: "new", positions: [[2, 0, 0], [1, 0, 0]] });
});
