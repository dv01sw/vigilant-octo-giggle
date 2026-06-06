import { eventBus } from "./event_bus.js";

const SETTINGS_KEY = "app_settings";
const OLD_SETTINGS_KEY = "layer_visibility_settings";

const isObject = (item) =>
  item && typeof item === "object" && !Array.isArray(item);

function deepMerge(target, ...sources) {
  if (!sources.length) return target;
  const source = sources.shift();

  if (isObject(target) && isObject(source)) {
    for (const key in source) {
      if (isObject(source[key])) {
        if (!target[key]) Object.assign(target, { [key]: {} });
        deepMerge(target[key], source[key]);
      } else {
        Object.assign(target, { [key]: source[key] });
      }
    }
  }
  return deepMerge(target, ...sources);
}

export const VISIBILITY = "visibility";
export const BACKGROUND = "background";
export const AIRCRAFTS = "aircrafts";
export const SHIPS = "ships";
export const TIME_ZONE = "timeZone";

class SettingsProvider {
  constructor() {
    this._defaults = {
      [TIME_ZONE]: "utc", // "utc" or "browser"
      [VISIBILITY]: {
        [BACKGROUND]: {
          oilAndGasPlatforms: true,
          sarAndMilitary: true,
          territorialWaters: true,
          hardLimits: false,
          grid: false,
        },
        [AIRCRAFTS]: {
          ngo: { point: true, track: true, trackWindow: 12 },
          state: { point: true, track: true, trackWindow: 12 },
          other: { point: true, track: false, trackWindow: 12 },
        },
        [SHIPS]: {
          ngo: { point: true, track: true, trackWindow: 36 },
          other: { point: true, track: true, trackWindow: 12 },
        },
      },
    };

    this._settings = JSON.parse(JSON.stringify(this._defaults)); // deep copy
    this.load();

    eventBus.on("settings:set", (e) => {
      const { key, value, origin } = e.detail;
      this.set(key, value, origin);
    });
  }

  load() {
    const savedSettingsRaw = localStorage.getItem(SETTINGS_KEY);
    if (savedSettingsRaw) {
      try {
        const savedSettings = JSON.parse(savedSettingsRaw);
        this._settings = deepMerge(
          JSON.parse(JSON.stringify(this._defaults)),
          savedSettings,
        );
      } catch (e) {
        console.error("Failed to load settings", e);
        this._settings = JSON.parse(JSON.stringify(this._defaults));
      }
    } else {
      this.migrateOldSettings();
    }
    this.save();
  }

  save() {
    localStorage.setItem(SETTINGS_KEY, JSON.stringify(this._settings));
  }

  get() {
    return JSON.parse(JSON.stringify(this._settings));
  }

  set(key, value, origin = null) {
    const keys = key.split(".");
    let current = this._settings;
    for (let i = 0; i < keys.length - 1; i++) {
      const k = keys[i];
      if (!current[k] || typeof current[k] !== "object") {
        current[k] = {};
      }
      current = current[k];
    }
    current[keys[keys.length - 1]] = value;

    this.save();
    eventBus.dispatch("settings:updated", { keys, value }, origin);
  }

  migrateOldSettings() {
    const oldSettingsRaw = localStorage.getItem(OLD_SETTINGS_KEY);
    if (!oldSettingsRaw) return;

    try {
      const oldSettings = JSON.parse(oldSettingsRaw);
      const newSettings = JSON.parse(JSON.stringify(this._defaults));

      // Migrate background layers
      if (oldSettings.backgroundLayers) {
        for (const key in oldSettings.backgroundLayers) {
          if (
            key in
            newSettings.visibility.background
          ) {
            newSettings.visibility.background[key] =
              oldSettings.backgroundLayers[key] === "visible";
          }
        }
      }

      // Migrate vessel types
      if (oldSettings.vesselTypes) {
        const { aircraft, ship } = oldSettings.vesselTypes;

        // aircraft: 0: all, 1: latest only, 2: hidden
        if (aircraft !== undefined) {
          const showPositions = aircraft < 2;
          const showTracks = aircraft < 1;
          for (const key in newSettings[VISIBILITY][AIRCRAFTS]) {
            newSettings[VISIBILITY][AIRCRAFTS][key].point = showPositions;
            newSettings[VISIBILITY][AIRCRAFTS][key].track = showTracks;
          }
        }

        if (ship !== undefined) {
          const showPositions = ship < 2;
          const showTracks = ship < 1;
          for (const key in newSettings[VISIBILITY][SHIPS]) {
            newSettings[VISIBILITY][SHIPS][key].point = showPositions;
            newSettings[VISIBILITY][SHIPS][key].track = showTracks;
          }
        }
      }

      this._settings = newSettings;

      localStorage.removeItem(OLD_SETTINGS_KEY);
      console.log("Migrated old settings.");
    } catch (e) {
      console.error("Failed to migrate old settings", e);
    }
  }
}

export const settingsProvider = new SettingsProvider();
