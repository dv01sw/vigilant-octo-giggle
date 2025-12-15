import {
  tracksToFeatures,
  latestPositionsToFeatures,
} from "./map_layer_manager.js";
import { calculateHeading, calculateSpeed } from "./geospatial_calculations.js";
import { eventBus } from "./event_bus.js";

// Helper to format timestamp
function formatPlaybackTime(timestamp) {
  return (
    new Date(timestamp * 1000)
      .toISOString()
      .replace("T", " ")
      .substring(0, 19) + "Z"
  );
}

export class PlaybackManager {
  constructor(map) {
    this.map = map;
    this.liveTracksData = {};
    this.playbackTracksData = {}; // a deep copy for playback
    this.active = false;
    this.playing = false;
    this.playbackSpeed = 1024; // speed up multiplier
    this.animationFrameId = null;
    this.keyHandler = this.onKeyDown.bind(this);

    eventBus.on("tracks:load", (e) => this.onTracksLoad(e.detail));
    eventBus.on("position:update", (e) => this.onPositionUpdate(e.detail));
    eventBus.on("track:update", (e) => this.onTrackUpdate(e.detail));

    // Time range: last 24 hours
    this.endTime = Math.floor(Date.now() / 1000);
    this.startTime = this.endTime - 24 * 3600;
    this.currentTime = this.startTime;
    this.trackWindow = 3 * 3600; // 3 hours

    this.initUI();
    this.setupEventListeners();
  }

  initUI() {
    this.playbackToggleBtn = document.getElementById("playback-toggle-btn");
    this.playbackContainer = document.getElementById("playback-container");
    this.playPauseBtn = document.getElementById("play-pause-btn");
    this.timeSlider = document.getElementById("time-slider");
    this.currentTimeDisplay = document.getElementById("current-time-display");

    this.timeSlider.min = this.startTime;
    this.timeSlider.max = this.endTime;
    this.timeSlider.value = this.currentTime;
  }

  setupEventListeners() {
    this.playbackToggleBtn.addEventListener("click", () => this.toggle());

    this.playPauseBtn.addEventListener("click", () => {
      if (this.playing) {
        this.pause();
      } else {
        this.play();
      }
    });

    this.timeSlider.addEventListener("input", (e) => {
      if (this.playing) this.pause();
      this.currentTime = parseInt(e.target.value, 10);
      this.updateMapData();
      this.updateTimeDisplay();
    });
  }

  onTracksLoad({ tracks }) {
    this.liveTracksData = tracks.reduce((acc, track) => {
      acc[track.id] = track;
      return acc;
    }, {});
  }

  onPositionUpdate(payload) {
    if (!this.active) return;
    const { id, timestamp, lat, lon, course } = payload;
    const track = this.liveTracksData[id];
    if (track) {
      const last = track.positions[0];
      if (!(last && last[1] === lat && last[2] === lon)) {
        track.positions.unshift([timestamp, lat, lon, course || 0]);
      }
    } else {
      console.warn(
        `Playback: Received update for position without having a track: ${id}.`,
      );
      eventBus.dispatch("tracks:request_all", {});
    }
  }

  onTrackUpdate({ track }) {
    if (!this.active) return;
    this.liveTracksData[track.id] = track;
  }

  onKeyDown(e) {
    if (this.active && e.key === "Escape") {
      this.toggle();
    }
  }

  toggle() {
    this.active = !this.active;
    const coordinatesDisplay = document.getElementById("coordinates-display");

    if (this.active) {
      this.endTime = Math.floor(Date.now() / 1000);
      this.startTime = this.endTime - 24 * 3600;
      this.timeSlider.min = this.startTime;
      this.timeSlider.max = this.endTime;
      // Clone it
      this.playbackTracksData = JSON.parse(JSON.stringify(this.liveTracksData));
      this.playbackContainer.classList.remove("hidden");
      coordinatesDisplay.classList.add("hidden");
      eventBus.dispatch("notification:show", {
        id: "playback-notification",
        message:
          "History replay active. Click the button again or press ESC to exit.",
        sticky: true,
      });
      this.playbackToggleBtn.classList.remove("bg-gray-600");
      this.playbackToggleBtn.classList.add("bg-blue-600");
      window.addEventListener("keydown", this.keyHandler);
      eventBus.dispatch("playback:started");
      this.start();
    } else {
      this.playbackContainer.classList.add("hidden");
      coordinatesDisplay.classList.remove("hidden");
      eventBus.dispatch("notification:hide", { id: "playback-notification" });
      this.playbackToggleBtn.classList.add("bg-gray-600");
      this.playbackToggleBtn.classList.remove("bg-blue-600");
      window.removeEventListener("keydown", this.keyHandler);
      eventBus.dispatch("playback:stopped");
      this.stop();
    }
  }

  start() {
    this.pause(); // Start in paused state
    this.currentTime = this.startTime;
    this.timeSlider.value = this.currentTime;
    if (this.map.getSource("cases")) {
      this.map.getSource("cases").setData({
        type: "FeatureCollection",
        features: [],
      });
    }
    this.updateMapData();
    this.updateTimeDisplay();
  }

  stop() {
    this.pause();
  }

  play() {
    if (this.currentTime >= this.endTime) {
      this.currentTime = this.startTime; // loop
    }
    this.playing = true;
    this.playPauseBtn.querySelector("span").className = "mdi mdi-pause";
    let lastFrameTime = performance.now();

    const animate = (currentTime) => {
      if (!this.playing) return;

      const deltaTime = currentTime - lastFrameTime;
      lastFrameTime = currentTime;

      const timeIncrement = (deltaTime / 1000) * this.playbackSpeed;
      this.currentTime += timeIncrement;

      if (this.currentTime >= this.endTime) {
        this.currentTime = this.endTime;
        this.pause();
      }

      this.timeSlider.value = this.currentTime;
      this.updateMapData();
      this.updateTimeDisplay();

      this.animationFrameId = requestAnimationFrame(animate);
    };
    this.animationFrameId = requestAnimationFrame(animate);
  }

  pause() {
    this.playing = false;
    this.playPauseBtn.querySelector("span").className = "mdi mdi-play";
    if (this.animationFrameId) {
      cancelAnimationFrame(this.animationFrameId);
      this.animationFrameId = null;
    }
  }

  updateTimeDisplay() {
    this.currentTimeDisplay.textContent = formatPlaybackTime(this.currentTime);
  }

  updateMapData() {
    if (!this.map.getSource("all-tracks") || !this.map.getSource("positions"))
      return;

    const positionFeatures = this.getPlaybackPositions(this.currentTime);
    const trackFeatures = this.getPlaybackTracks(this.currentTime);

    this.map.getSource("positions").setData({
      type: "FeatureCollection",
      features: latestPositionsToFeatures(positionFeatures),
    });
    this.map.getSource("all-tracks").setData({
      type: "FeatureCollection",
      features: tracksToFeatures(trackFeatures),
    });
  }

  getPlaybackPositions(timestamp) {
    return Object.values(this.playbackTracksData)
      .map((track) => {
        let firstPos, secondPos;
        for (let i = 0; i < track.positions.length; i++) {
          if (track.positions[i][0] <= timestamp) {
            firstPos = track.positions[i];
            secondPos = track.positions[i + 1];
            break;
          }
        }

        if (!firstPos) return null;

        const course =
          calculateHeading(secondPos, firstPos) || firstPos[3] || 0;
        const speed = calculateSpeed(secondPos, firstPos);

        return {
          lat: firstPos[1],
          lon: firstPos[2],
          id: track.id,
          type: track.type,
          actor: track.actor,
          name: track.name,
          timestamp: firstPos[0],
          course: course,
          speed: speed,
          favourite: track.favourite,
        };
      })
      .filter((p) => p);
  }

  getPlaybackTracks(timestamp) {
    const trackWindowStart = timestamp - this.trackWindow;

    const newTracks = {};
    Object.values(this.playbackTracksData).forEach((track) => {
      const slicedPositions = track.positions.filter(
        (p) => p[0] >= trackWindowStart && p[0] <= timestamp,
      );

      if (slicedPositions.length >= 2) {
        newTracks[track.id] = {
          ...track,
          positions: slicedPositions,
        };
      }
    });

    return newTracks;
  }
}
