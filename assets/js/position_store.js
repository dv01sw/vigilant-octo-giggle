import { openDb as openIndexedDb, deleteDb as deleteIndexedDb } from "./idb.js";

const DATABASE_PREFIX = "ccm-positions-";
const DATABASE_LIST_KEY = "ccm-position-databases";
const SYNC_KEY = "full-sync";
const LAST_POSITION_KEY = "last-position";
// The time of the last position is written at most this often.
const LAST_POSITION_WRITE_INTERVAL_MS = 60000;
export const STATUS_EVENT = "positionstore:status";

function cleanTrack(track) {
  const {
    dirty: _dirty,
    featureCache: _featureCache,
    cacheStartTime: _cacheStartTime,
    cacheEndTime: _cacheEndTime,
    ...data
  } = track;
  return data;
}

// Merges two versions of a track. Positions are deduplicated and sorted newest first.
export function mergeTrack(previous, incoming) {
  if (!previous) return cleanTrack(incoming);
  const positions = new Map();
  for (const position of [...(previous.positions || []), ...(incoming.positions || [])]) {
    positions.set(JSON.stringify(position), position);
  }
  return {
    ...cleanTrack(previous),
    ...cleanTrack(incoming),
    positions: [...positions.values()].sort((a, b) => b[0] - a[0]),
  };
}

function readDatabaseList() {
  try {
    return JSON.parse(localStorage.getItem(DATABASE_LIST_KEY) || "[]");
  } catch {
    return [];
  }
}

// Keeps the live map's tracks in the browser so the map can be shown offline.
export class PositionStore {
  constructor(userId, { openDb = openIndexedDb } = {}) {
    this.name = `${DATABASE_PREFIX}${userId}`;
    this.db = openDb(this.name);
    this.queue = Promise.resolve();
    this.counts = new Map();
    this.connected = false;
    this.syncing = false;
    this.error = null;
    this.lastSync = null;
    this.lastIncrementalAt = null;
    this.lastIncrementalWrittenAt = 0;
    this.loaded = false;

    localStorage.setItem(
      DATABASE_LIST_KEY,
      JSON.stringify([...new Set([...readDatabaseList(), this.name])]),
    );
    this.emit();
  }

  status() {
    return {
      state: this.error
        ? "error"
        : !this.loaded
          ? "loading"
          : this.syncing
            ? "syncing"
            : this.connected
              ? "up to date"
              : "offline",
      tracks: this.counts.size,
      positions: [...this.counts.values()].reduce((sum, count) => sum + count, 0),
      lastSync: this.lastSync,
      lastIncrementalAt: this.lastIncrementalAt,
      connected: this.connected,
      error: this.error,
    };
  }

  emit() {
    window.dispatchEvent(new CustomEvent(STATUS_EVENT, { detail: this.status() }));
  }

  setConnected(connected) {
    this.connected = connected;
    if (!connected) this.syncing = false;
    this.emit();
  }

  beginSync() {
    this.syncing = true;
    this.error = null;
    this.emit();
  }

  // IndexedDB operations run one at a time so read-modify-write updates never interleave.
  enqueue(operation) {
    const result = this.queue.then(operation);
    this.queue = result.catch((error) => {
      this.error = error?.message || String(error);
      this.emit();
    });
    return result;
  }

  setCount(track) {
    this.counts.set(String(track.id), track.positions?.length || 0);
  }

  loadTracks() {
    return this.enqueue(async () => {
      const tracks = (await this.db.getAll("tracks")).map((record) => record.track);
      this.counts = new Map();
      tracks.forEach((track) => this.setCount(track));
      this.lastSync = (await this.db.get("meta", SYNC_KEY))?.at || this.lastSync;
      this.lastIncrementalAt =
        this.lastIncrementalAt || (await this.db.get("meta", LAST_POSITION_KEY))?.at || null;
      this.loaded = true;
      this.emit();
      return tracks;
    });
  }

  saveTrack(track) {
    return this.enqueue(async () => {
      const id = String(track.id);
      const previous = await this.db.get("tracks", id);
      const savedTrack = mergeTrack(previous?.track, track);
      await this.db.put("tracks", { id, track: savedTrack });
      this.setCount(savedTrack);
      this.error = null;
      this.emit();
      return savedTrack;
    });
  }

  applyPosition({ id, timestamp, lat, lon, type }) {
    const receivedAt = new Date().toISOString();
    this.lastIncrementalAt = receivedAt;
    this.emit();

    return this.enqueue(async () => {
      if (Date.now() - this.lastIncrementalWrittenAt > LAST_POSITION_WRITE_INTERVAL_MS) {
        this.lastIncrementalWrittenAt = Date.now();
        await this.db.put("meta", { key: LAST_POSITION_KEY, at: receivedAt });
      }
      const key = String(id);
      const record = (await this.db.get("tracks", key)) || {
        id: key,
        track: { id, type, name: id, positions: [] },
      };
      const positions = record.track.positions || [];
      if (positions.some((pos) => pos[0] === timestamp && pos[1] === lat && pos[2] === lon)) {
        return;
      }
      const index = positions.findIndex((pos) => pos[0] < timestamp);
      positions.splice(index === -1 ? positions.length : index, 0, [timestamp, lat, lon]);
      const track = { ...record.track, positions };
      await this.db.put("tracks", { id: key, track });
      this.setCount(track);
      this.error = null;
      this.emit();
    });
  }

  // Merges a full server snapshot into the cache. Tracks missing from the
  // snapshot are kept, so a partial snapshot after a reconnect loses nothing.
  replaceTracks(tracks) {
    this.syncing = true;
    this.emit();
    return this.enqueue(async () => {
      try {
        const previous = new Map(
          (await this.db.getAll("tracks")).map((record) => [record.id, record.track]),
        );
        const records = tracks.map((track) => {
          const id = String(track.id);
          return { id, track: mergeTrack(previous.get(id), track) };
        });
        await this.db.putMany("tracks", records);

        const at = new Date().toISOString();
        await this.db.put("meta", { key: SYNC_KEY, at });
        this.lastSync = at;

        const incoming = new Set(records.map((record) => record.id));
        const mergedTracks = [
          ...records.map((record) => record.track),
          ...[...previous.entries()]
            .filter(([id]) => !incoming.has(id))
            .map(([, track]) => track),
        ];
        this.counts = new Map();
        mergedTracks.forEach((track) => this.setCount(track));
        this.error = null;
        return mergedTracks;
      } finally {
        this.syncing = false;
        this.emit();
      }
    });
  }

  static async clearAll({ deleteDb = deleteIndexedDb } = {}) {
    await Promise.all(readDatabaseList().map((name) => deleteDb(name)));
    localStorage.removeItem(DATABASE_LIST_KEY);
  }
}
