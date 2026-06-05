import {
  tracksToFeatures,
  latestPositionsToFeatures,
  casePositionsToFeatures,
} from "./map_layer_manager.js";
import { calculateHeading, calculateSpeed } from "./geospatial_calculations.js";
import { eventBus } from "./event_bus.js";
import { toolStateManager } from "./tool_state_manager.js";
import { settingsProvider, TIME_ZONE } from "./settings_provider.js";
import { formatTimestamp } from "./timezone.js";

export class PlaybackManager {
  constructor(map, dataManager) {
    this.map = map;
    this.dataManager = dataManager;
    this.playbackTracksData = {}; // a deep copy for playback
    this.active = false;
    this.playing = false;
    this.playbackSpeed = 1024; // speed up multiplier
    this.animationFrameId = null;
    this.keyHandler = this.onKeyDown.bind(this);

    // Default Time range (will be updated on toggle)
    this.endTime = Math.floor(Date.now() / 1000);
    this.startTime = this.endTime - 24 * 3600;
    this.currentTime = this.startTime;
    this.trackWindow = 3 * 3600; // 3 hours

    this.initUI();
    this.setupEventListeners();

    // Sync with existing state if we were instantiated after the tool was set
    const currentTool = toolStateManager.getActiveTool();
    if (currentTool === "playback" && !this.active) {
      this.toggle();
    }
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
    this.updateTimeDisplay();
  }

  setupEventListeners() {
    this.onToolStateChanged = (e) => {
      const isPlaybackTool = e.detail.activeTool === "playback";
      if (isPlaybackTool && !this.active) {
        this.toggle();
      } else if (!isPlaybackTool && this.active) {
        this.toggle();
      }
    };
    eventBus.on("tool:state_changed", this.onToolStateChanged);

    // If data arrives while we are active, we must refresh our buffers
    this.onDataLoaded = () => {
      if (this.active) {
        this.syncBuffers();
      }
    };
    eventBus.on("data:tracks_loaded", this.onDataLoaded);
    eventBus.on("data:cases_updated", this.onDataLoaded);

    this.onPlayPauseClick = () => {
      if (this.playing) {
        this.pause();
      } else {
        this.play();
      }
    };
    this.playPauseBtn.addEventListener("click", this.onPlayPauseClick);

    this.onTimeSliderInput = (e) => {
      if (this.playing) this.pause();
      this.currentTime = parseInt(e.target.value, 10);
      this.updateMapData();
      this.updateTimeDisplay();
    };
    this.timeSlider.addEventListener("input", this.onTimeSliderInput);
  }

  destroy() {
    this.stop();
    if (this.active) this.toggle(); // Ensure it cleans up its active state
    
    eventBus.off("tool:state_changed", this.onToolStateChanged);
    eventBus.off("data:tracks_loaded", this.onDataLoaded);
    eventBus.off("data:cases_updated", this.onDataLoaded);
    
    if (this.playPauseBtn) {
      this.playPauseBtn.removeEventListener("click", this.onPlayPauseClick);
    }
    if (this.timeSlider) {
      this.timeSlider.removeEventListener("input", this.onTimeSliderInput);
    }
  }

  onKeyDown(e) {
    if (this.active && e.key === "Escape") {
      this.toggle();
    }
  }

  toggle() {
    this.active = !this.active;
    const coordinatesDisplay = document.getElementById("coordinates-display");
    const btn = this.playbackToggleBtn;

    const activeClasses = btn.dataset.activeClass ? btn.dataset.activeClass.split(" ").filter((c) => c) : ["bg-blue-600"];
    const inactiveClasses = btn.dataset.inactiveClass ? btn.dataset.inactiveClass.split(" ").filter((c) => c) : ["bg-gray-600"];

    if (this.active) {
      this.syncBuffers();

      coordinatesDisplay.classList.add("hidden");
      eventBus.dispatch("notification:show", {
        id: "playback-notification",
        message:
          "History replay active. Press <kbd class='kbd -mx-2 text-black dark:text-white'>ESC</kbd> to exit.",
        allowHtml: true,
        sticky: true,
        type: "info"
      });

      btn.classList.remove(...inactiveClasses);
      btn.classList.add(...activeClasses);

      window.addEventListener("keydown", this.keyHandler);
      eventBus.dispatch("map:playback_started");
      this.start();
    } else {
      coordinatesDisplay.classList.remove("hidden");
      eventBus.dispatch("notification:hide", { id: "playback-notification" });

      btn.classList.remove(...activeClasses);
      btn.classList.add(...inactiveClasses);

      window.removeEventListener("keydown", this.keyHandler);
      eventBus.dispatch("map:playback_stopped");
      this.stop();
    }
  }

  syncBuffers() {
    // Ensure we have data as an object
    let tracksToClone = this.dataManager.tracksData || {};
    if (Array.isArray(tracksToClone)) {
      tracksToClone = tracksToClone.reduce((acc, t) => {
        acc[t.id] = t;
        return acc;
      }, {});
    }

    // Clone it
    this.playbackTracksData = JSON.parse(JSON.stringify(tracksToClone));

    const allTracks = Object.values(this.playbackTracksData);
    let minTs = Infinity;
    let maxTs = -Infinity;
    let hasPositions = false;

    for (const track of allTracks) {
      if (track.positions && track.positions.length > 0) {
        hasPositions = true;
        for (const pos of track.positions) {
          const ts = pos[0];
          if (ts < minTs) minTs = ts;
          if (ts > maxTs) maxTs = ts;
        }
      }
    }

    if (hasPositions) {
      const wasEmpty = this.startTime === Infinity || this.endTime === -Infinity || this.startTime === this.endTime - 24 * 3600;
      
      this.startTime = minTs;
      this.endTime = maxTs;
      
      // If we just got our first data, reset current time to start
      if (wasEmpty) {
        this.currentTime = this.startTime;
      }
    } else {
      this.endTime = Math.floor(Date.now() / 1000);
      this.startTime = this.endTime - 24 * 3600;
      this.currentTime = this.startTime;
    }
    
    if (this.active) {
      this.updateMapData();
      this.updateTimeDisplay();
    }
  }

  start() {
    this.pause(); // Start in paused state
    this.timeSlider.min = this.startTime;
    this.timeSlider.max = this.endTime;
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
    this.currentTimeDisplay.textContent = formatTimestamp(
      this.currentTime,
      settingsProvider.get()[TIME_ZONE],
    );
  }

  updateMapData() {
    if (!this.map.getSource("all-tracks") || !this.map.getSource("positions"))
      return;

    const positionFeatures = this.getPlaybackPositions(this.currentTime);
    const trackWindowStart = this.currentTime - this.trackWindow;
    const trackFeatures = tracksToFeatures(this.playbackTracksData, {
      startTime: trackWindowStart,
      endTime: this.currentTime,
    });

    this.map.getSource("positions").setData({
      type: "FeatureCollection",
      features: latestPositionsToFeatures(positionFeatures),
    });
    this.map.getSource("all-tracks").setData({
      type: "FeatureCollection",
      features: trackFeatures,
    });

    if (this.map.getSource("cases")) {
      const visibleCases = (this.dataManager.casePositions || [])
        .map((caseData) => {
          const visiblePositions = caseData.positions.filter(
            (p) => p[0] <= this.currentTime,
          );

          if (visiblePositions.length > 0) {
            return { ...caseData, positions: visiblePositions };
          }
          return null;
        })
        .filter((c) => c);

      this.map.getSource("cases").setData({
        type: "FeatureCollection",
        features: casePositionsToFeatures(visibleCases),
      });
    }
  }

  getPlaybackPositions(timestamp) {
    return Object.values(this.playbackTracksData)
      .map((track) => {
        if (!track.positions || track.positions.length === 0) return null;
        let firstPos, secondPos;
        for (let i = 0; i < track.positions.length; i++) {
          if (track.positions[i][0] <= timestamp) {
            firstPos = track.positions[i];
            secondPos = track.positions[i + 1];
            break;
          }
        }

        if (!firstPos) return null;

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
          course: course,
          speed: speed,
          favourite: track.favourite,
        };
      })
      .filter((p) => p);
  }
}
