import { eventBus } from "./event_bus.js";
import { calculateHeading, calculateSpeed } from "./geospatial_calculations.js";
import {
  tracksToFeatures,
  latestPositionsToFeatures,
  casePositionsToFeatures,
} from "./map_layer_manager.js";

export class MapDataManager {
  constructor(hook, map) {
    this.hook = hook;
    this.map = map;
    this.tracksData = {};
    this.casePositions = [];
    this.isPlaybackActive = false;
    this.pendingTracks = null;

    this.setupEventListeners();
  }

  setupEventListeners() {
    this.hook.handlePositionUpdate = (payload) => {
      this.processPositionUpdate(payload);
      if (!this.isPlaybackActive) this.updateTrackSources();
      eventBus.dispatch("data:position_updated", payload);
    };

    this.hook.handleTrackUpdate = (payload) => {
      const { track } = payload;
      this.tracksData[track.id] = track;
      if (!this.isPlaybackActive) this.updateTrackSources();
      eventBus.dispatch("data:track_updated", payload);
    };

    this.hook.handleTracksLoaded = ({ tracks }) => {
      this.tracksData = tracks.reduce((acc, track) => {
        acc[track.id] = track;
        return acc;
      }, {});

      if (!this.isPlaybackActive) {
        if (this.map.isStyleLoaded()) {
          this.updateTrackSources();
        } else {
          this.pendingTracks = this.tracksData;
        }
      }
      eventBus.dispatch("data:tracks_loaded", { tracks });
    };

    this.hook.handleCasesUpdated = ({ case_positions }) => {
      this.casePositions = case_positions;
      if (!this.isPlaybackActive) {
        this.updateCases();
      }
      eventBus.dispatch("data:cases_updated", { case_positions });
    };

    this.hook.handleEvent("position_update", this.hook.handlePositionUpdate);
    this.hook.handleEvent("track_update", this.hook.handleTrackUpdate);
    this.hook.handleEvent("load_tracks", this.hook.handleTracksLoaded);
    this.hook.handleEvent("case_update", this.hook.handleCasesUpdated);

    eventBus.on("map:playback_started", this.onPlaybackStarted);
    eventBus.on("map:playback_stopped", this.onPlaybackStopped);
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
    eventBus.off("map:playback_started", this.onPlaybackStarted);
    eventBus.off("map:playback_stopped", this.onPlaybackStopped);
  }

  processPositionUpdate(payload) {
    const { id, timestamp, lat, lon, course } = payload;
    const track = this.tracksData[id];
    if (track) {
      const last = track.positions[0];
      if (!(last && last[1] === lat && last[2] === lon)) {
        track.positions.unshift([timestamp, lat, lon, course || 0]);
      }
    } else {
      console.warn(`No track for position update ${id}. Requesting full set.`);
      eventBus.dispatch("data:tracks_requested", {});
    }
  }

  getLatestPositionsFromTracks() {
    return Object.values(this.tracksData).map((track) => {
      const firstPos = track.positions[0];
      const secondPos = track.positions[1];
      const course = calculateHeading(secondPos, firstPos) || 0;
      const speed = calculateSpeed(secondPos, firstPos);
      return {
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
    });
  }

  updateTrackSources() {
    if (!this.map.getSource("all-tracks")) return;

    this.map.getSource("all-tracks").setData({
      type: "FeatureCollection",
      features: tracksToFeatures(this.tracksData),
    });

    if (this.map.getSource("positions")) {
      const latestPositions = this.getLatestPositionsFromTracks();
      this.map.getSource("positions").setData({
        type: "FeatureCollection",
        features: latestPositionsToFeatures(latestPositions),
      });
    }
  }

  updateCases() {
    if (!this.map.getSource("cases")) return;
    this.map.getSource("cases").setData({
      type: "FeatureCollection",
      features: casePositionsToFeatures(this.casePositions),
    });
  }

  syncInitialData(dataset) {
    if (dataset.casePositions) {
      this.casePositions = JSON.parse(dataset.casePositions);
      this.updateCases();
    }
  }
}
