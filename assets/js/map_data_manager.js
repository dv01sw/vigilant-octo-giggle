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

export class MapDataManager {
  constructor(hook, map) {
    this.hook = hook;
    this.map = map;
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

    this.setupEventListeners();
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

  setupEventListeners() {
    if (this.hasTool("live_tracks")) {
      this.hook.handlePositionUpdate = (payload) => {
        this.processPositionUpdate(payload, this.hook.loadedGrids);
        this.scheduleTrackUpdate();
        eventBus.dispatch("data:position_updated", payload);
      };

      this.hook.handlePositionsUpdate = ({ positions }) => {
        positions.forEach((pos) =>
          this.processPositionUpdate(pos, this.hook.loadedGrids),
        );
        this.scheduleTrackUpdate();
        eventBus.dispatch("data:positions_updated", { positions });
      };

      this.hook.handleTrackUpdate = (payload) => {
        const { track } = payload;
        track.dirty = true;
        this.tracksData[track.id] = track;
        this.markInitialTracksReceived();
        this.scheduleTrackUpdate();
        eventBus.dispatch("data:track_updated", payload);
      };

      this.hook.handleTracksLoaded = ({ tracks }) => {
        this.markInitialTracksReceived();

        // Merge new tracks into existing data
        tracks.forEach((track) => {
          track.dirty = true;
          this.tracksData[track.id] = track;
        });

        if (!this.isPlaybackActive) {
          if (this.map.isStyleLoaded()) {
            this.scheduleTrackUpdate();
          } else {
            this.pendingTracks = this.tracksData;
          }
        }
        eventBus.dispatch("data:tracks_loaded", { tracks });
      };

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
    if (this.hasTool("playback")) {
      eventBus.off("map:playback_started", this.onPlaybackStarted);
      eventBus.off("map:playback_stopped", this.onPlaybackStopped);
    }
  }

  processPositionUpdate(payload, loadedGrids) {
    const { id, timestamp, lat, lon, grid } = payload;

    // If grid info is provided, ignore updates for grids that are not currently loaded/visible
    if (grid && loadedGrids && !loadedGrids.has(grid)) {
      return;
    }

    const track = this.tracksData[id];
    if (track) {
      const last = track.positions[0];
      if (!(last && last[1] === lat && last[2] === lon)) {
        track.positions.unshift([timestamp, lat, lon]);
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
