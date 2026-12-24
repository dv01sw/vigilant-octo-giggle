import { eventBus } from "./event_bus.js";
import { calculateHeading, calculateSpeed } from "./geospatial_calculations.js";
import {
  tracksToFeatures,
  latestPositionsToFeatures,
  casePositionsToFeatures,
  departureCountsToFeatures,
  caseRouteDensityToFeatures,
} from "./map_layer_manager.js";
import {
  settingsProvider,
  VISIBILITY,
  AIRCRAFTS,
  SHIPS,
} from "./settings_provider.js";
import { mergeTrack } from "./position_store.js";

const FULL_SYNC_RETRY_START = 5000;
const FULL_SYNC_RETRY_MAX = 60000;

export class MapDataManager {
  constructor(hook, map, store = null) {
    this.hook = hook;
    this.map = map;
    this.store = store;
    this.tracksData = {};
    this.casePositions = [];
    this.departureCounts = [];
    this.caseRouteDensity = [];
    this.mapToolData = {};
    this.isPlaybackActive = false;
    this.pendingTracks = null;
    this.updateScheduled = false;
    this.awaitingInitialTracks = true;
    this.hasTool = hook.hasTool || (() => false);
    this.fullSyncRetryDelay = FULL_SYNC_RETRY_START;
    this.fullSyncRetryTimer = null;

    this.ready = this.loadCachedTracks();
    this.trackEventQueue = this.ready;
    this.setupEventListeners();
  }

  // Shows the tracks kept in the browser before (or without) the server answering.
  async loadCachedTracks() {
    if (!this.store || !this.hasTool("live_tracks")) return;
    try {
      const tracks = await (this.store.initialTracksPromise || this.store.loadTracks());
      this.store.initialTracksPromise = null;
      if (this.destroyed) return;
      tracks.forEach((track) => {
        track.dirty = true;
        this.tracksData[track.id] = track;
      });
      if (tracks.length > 0) this.markInitialTracksReceived();
      this.scheduleTrackUpdate();
      eventBus.dispatch("data:tracks_loaded", { tracks });
    } catch (error) {
      console.warn("Unable to load cached positions", error);
    }
  }

  scheduleFullSyncRetry() {
    if (this.fullSyncRetryTimer || this.destroyed) return;
    console.warn("Full track snapshot unavailable; retrying while keeping cached positions");
    this.fullSyncRetryTimer = setTimeout(() => {
      this.fullSyncRetryTimer = null;
      if (this.hook.socketReady) {
        this.hook.pushIfConnected?.("request_full_tracks", {});
      }
    }, this.fullSyncRetryDelay);
    this.fullSyncRetryDelay = Math.min(this.fullSyncRetryDelay * 2, FULL_SYNC_RETRY_MAX);
  }

  setTracksLoading(isLoading) {
    if (typeof this.hook.setTracksLoading === "function") {
      this.hook.setTracksLoading(isLoading);
    }
  }

  markInitialTracksReceived() {
    if (!this.awaitingInitialTracks) return;

    this.awaitingInitialTracks = false;
    this.setTracksLoading(false);
  }

  scheduleTrackUpdate() {
    if (this.isPlaybackActive || this.updateScheduled) return;

    this.updateScheduled = true;
    requestAnimationFrame(() => {
      this.updateTrackSources();
      this.updateScheduled = false;
    });
  }

  // Apply incremental replies after any earlier snapshot has finished replacing the cache.
  queueTrackEvent(handler) {
    return (payload) => {
      const result = this.trackEventQueue.then(() => {
        if (!this.destroyed) return handler(payload);
      });
      this.trackEventQueue = result.catch((error) => {
        console.error("Unable to apply track event", error);
      });
      return result;
    };
  }

  setupEventListeners() {
    if (this.hasTool("live_tracks")) {
      this.hook.handlePositionUpdate = this.queueTrackEvent((payload) => {
        this.processPositionUpdate(payload, this.hook.loadedGrids);
        this.scheduleTrackUpdate();
        eventBus.dispatch("data:position_updated", payload);
      });

      this.hook.handlePositionsUpdate = this.queueTrackEvent(({ positions }) => {
        positions.forEach((pos) =>
          this.processPositionUpdate(pos, this.hook.loadedGrids),
        );
        this.scheduleTrackUpdate();
        eventBus.dispatch("data:positions_updated", { positions });
      });

      this.hook.handleTrackUpdate = this.queueTrackEvent((payload) => {
        const { track } = payload;
        const mergedTrack = mergeTrack(this.tracksData[track.id], track);
        mergedTrack.dirty = true;
        this.tracksData[track.id] = mergedTrack;
        this.store?.saveTrack(mergedTrack).catch(() => {});
        this.markInitialTracksReceived();
        this.scheduleTrackUpdate();
        eventBus.dispatch("data:track_updated", payload);
      });

      this.hook.handleTracksLoaded = this.queueTrackEvent(({ tracks }) => {
        this.markInitialTracksReceived();

        // Merge new tracks into existing data
        tracks.forEach((track) => {
          const mergedTrack = mergeTrack(this.tracksData[track.id], track);
          mergedTrack.dirty = true;
          this.tracksData[track.id] = mergedTrack;
          this.store?.saveTrack(mergedTrack).catch(() => {});
        });

        if (!this.isPlaybackActive) {
          if (this.map.isStyleLoaded()) {
            this.scheduleTrackUpdate();
          } else {
            this.pendingTracks = this.tracksData;
          }
        }
        eventBus.dispatch("data:tracks_loaded", { tracks });
      });

      this.hook.handleFullTracks = this.queueTrackEvent(async ({ tracks }) => {
        if (!Array.isArray(tracks)) {
          this.markInitialTracksReceived();
          this.scheduleFullSyncRetry();
          return;
        }
        clearTimeout(this.fullSyncRetryTimer);
        this.fullSyncRetryTimer = null;
        this.fullSyncRetryDelay = FULL_SYNC_RETRY_START;
        const cachedTracks = await this.store?.replaceTracks(tracks).catch(() => null);
        if (this.destroyed) return;
        const snapshotTracks = cachedTracks || tracks;
        const next = {};
        snapshotTracks.forEach((track) => {
          track.dirty = true;
          next[track.id] = track;
        });
        this.tracksData = next;
        this.latestPositionsCache = {};
        this.markInitialTracksReceived();
        if (this.map.isStyleLoaded?.() === false) {
          this.pendingTracks = this.tracksData;
        } else {
          this.scheduleTrackUpdate();
        }
        eventBus.dispatch("data:tracks_loaded", { tracks: snapshotTracks });
      });

      this.hook.cullTracks = (currentGrids) => {
        let changed = false;
        Object.keys(this.tracksData).forEach((id) => {
          const track = this.tracksData[id];
          if (track.positions && track.positions.length > 0) {
            // Check if ANY part of the track is in visible grids
            // We sample every 5 points to be efficient but still catch long tails
            const isVisible = track.positions.some((pos, index) => {
              if (index % 5 !== 0 && index !== track.positions.length - 1)
                return false;

              const [_ts, lat, lon] = pos;
              const latIdx = Math.floor((lat + 90) / 4);
              const lonIdx = Math.floor((lon + 180) / 4);
              const gridKey = `${latIdx},${lonIdx}`;
              return currentGrids.has(gridKey);
            });

            if (!isVisible) {
              delete this.tracksData[id];
              changed = true;
            }
          }
        });

        if (changed) {
          this.scheduleTrackUpdate();
        }
      };
    }

    if (this.hasTool("case_layers")) {
      this.hook.handleCasesUpdated = ({ case_positions }) => {
        this.casePositions = case_positions;
        if (!this.isPlaybackActive) {
          this.updateCases();
          if (this.hasTool("fit_cases") && this.hook.interactionManager) {
            this.hook.interactionManager.fitBoundsToCases();
          }
        }
        eventBus.dispatch("data:cases_updated", { case_positions });
      };
    }

    this.hook.handleMapToolData = ({ id, geojson }) => {
      const extension = this.hook.mapExtensions.find((tool) => tool.id === id);
      if (!extension) return;

      this.mapToolData[id] = geojson;
      const source = this.map?.getSource(extension.source);
      if (source) source.setData(geojson);
      eventBus.dispatch("data:map_tool_loaded", { id, geojson });
    };

    if (this.hasTool("live_tracks")) {
      this.hook.handleEvent("position_update", this.hook.handlePositionUpdate);
      this.hook.handleEvent("positions_update", this.hook.handlePositionsUpdate);
      this.hook.handleEvent("track_update", this.hook.handleTrackUpdate);
      this.hook.handleEvent("load_tracks", this.hook.handleTracksLoaded);
      this.hook.handleEvent("full_tracks_snapshot", this.hook.handleFullTracks);
    }

    if (this.hasTool("case_layers")) {
      this.hook.handleEvent("case_update", this.hook.handleCasesUpdated);
    }

    this.hook.handleEvent("map_tool_data", this.hook.handleMapToolData);

    if (this.hasTool("playback")) {
      eventBus.on("map:playback_started", this.onPlaybackStarted);
      eventBus.on("map:playback_stopped", this.onPlaybackStopped);
    }
  }

  onPlaybackStarted = () => {
    this.isPlaybackActive = true;
  };

  onPlaybackStopped = () => {
    this.isPlaybackActive = false;
    this.updateTrackSources();
    this.updateCases();
  };

  destroy() {
    this.destroyed = true;
    clearTimeout(this.fullSyncRetryTimer);
    if (this.hasTool("playback")) {
      eventBus.off("map:playback_started", this.onPlaybackStarted);
      eventBus.off("map:playback_stopped", this.onPlaybackStopped);
    }
  }

  processPositionUpdate(payload, loadedGrids) {
    const { id, timestamp, lat, lon, grid } = payload;

    // Persist every incoming position, including tracks outside the viewport.
    this.store?.applyPosition(payload).catch(() => {});

    // If grid info is provided, ignore rendering updates for grids outside the viewport.
    if (grid && loadedGrids && !loadedGrids.has(grid)) {
      return;
    }

    const track = this.tracksData[id];
    if (track) {
      const exists = track.positions.some(
        (pos) => pos[0] === timestamp && pos[1] === lat && pos[2] === lon,
      );
      if (!exists) {
        const index = track.positions.findIndex((pos) => pos[0] < timestamp);
        track.positions.splice(
          index === -1 ? track.positions.length : index,
          0,
          [timestamp, lat, lon],
        );
        track.dirty = true;
      }
    } else {
      console.warn(`No track for position update ${id}. Requesting single track.`);
      eventBus.dispatch("data:track_requested", { id });
    }
  }

  getLatestPositionsFromTracks() {
    if (!this.latestPositionsCache) this.latestPositionsCache = {};

    Object.values(this.tracksData).forEach((track) => {
      if (track.dirty || !this.latestPositionsCache[track.id]) {
        const firstPos = track.positions[0];
        if (!firstPos) return;
        const secondPos = track.positions[1];
        const course = calculateHeading(secondPos, firstPos) || 0;
        const speed = calculateSpeed(secondPos, firstPos);
        this.latestPositionsCache[track.id] = {
          lat: firstPos[1],
          lon: firstPos[2],
          id: track.id,
          type: track.type,
          actor: track.actor,
          name: track.name,
          timestamp: firstPos[0],
          course,
          speed,
          favourite: track.favourite,
        };
      }
    });

    // Remove culled tracks from cache
    const currentIds = new Set(Object.keys(this.tracksData));
    Object.keys(this.latestPositionsCache).forEach((id) => {
      if (!currentIds.has(id)) delete this.latestPositionsCache[id];
    });

    return Object.values(this.latestPositionsCache);
  }

  getTrackVisibility(track) {
    const visibilitySettings = settingsProvider.get()[VISIBILITY];

    if (track.type === "aircraft") {
      const category =
        track.actor === "ngo"
          ? "ngo"
          : ["state", "frontex"].includes(track.actor)
            ? "state"
            : "other";

      return visibilitySettings[AIRCRAFTS][category];
    }

    if (track.type === "ship") {
      return track.favourite ? visibilitySettings[SHIPS].ngo : visibilitySettings[SHIPS].other;
    }

    return { point: true, track: true };
  }

  updateTrackSources() {
    if (!this.map.getSource("all-tracks")) return;

    const visibleTrackData = Object.values(this.tracksData);
    const tracksWithVisibleLines = visibleTrackData.filter(
      (track) => this.getTrackVisibility(track).track,
    );

    const tracksFeatures = tracksToFeatures(tracksWithVisibleLines);
    this.map.getSource("all-tracks").setData({
      type: "FeatureCollection",
      features: tracksFeatures,
    });

    if (this.map.getSource("positions")) {
      const latestPositions = this.getLatestPositionsFromTracks().filter(
        (track) => this.getTrackVisibility(track).point,
      );
      this.map.getSource("positions").setData({
        type: "FeatureCollection",
        features: latestPositionsToFeatures(latestPositions),
      });
    }

    // Reset dirty flags after update
    Object.values(this.tracksData).forEach((track) => {
      track.dirty = false;
    });
  }

  updateCases() {
    if (!this.map.getSource("cases")) return;
    this.map.getSource("cases").setData({
      type: "FeatureCollection",
      features: casePositionsToFeatures(this.casePositions),
    });
  }

  updateDepartureCounts() {
    const source = this.map.getSource("departure-counts");
    if (!source) return;

    source.setData({
      type: "FeatureCollection",
      features: departureCountsToFeatures(this.departureCounts),
    });
  }

  updateCaseRouteDensity() {
    const source = this.map.getSource("case-route-density");
    if (!source) return;

    source.setData({
      type: "FeatureCollection",
      features: caseRouteDensityToFeatures(this.caseRouteDensity),
    });
  }

  syncInitialData(dataset) {
    if (dataset.casePositions) {
      this.casePositions = JSON.parse(dataset.casePositions);
      this.updateCases();
      if (this.hasTool("fit_cases") && this.hook.interactionManager) {
        this.hook.interactionManager.fitBoundsToCases();
      }
    }

    if (dataset.departureCounts) {
      this.departureCounts = JSON.parse(dataset.departureCounts);
      this.updateDepartureCounts();
    }

    if (dataset.caseRouteDensity) {
      this.caseRouteDensity = JSON.parse(dataset.caseRouteDensity);
      this.updateCaseRouteDensity();
    }
  }
}
