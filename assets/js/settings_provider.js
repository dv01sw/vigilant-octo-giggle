import { eventBus } from "./event_bus.js";

const SETTINGS_KEY = "app_settings";

const isObject = (item) =>
  item && typeof item === "object" && !Array.isArray(item);

const clone = (value) => JSON.parse(JSON.stringify(value));
const hasOwn = (object, key) =>
  Object.prototype.hasOwnProperty.call(object, key);

export const VISIBILITY = "visibility";
export const BACKGROUND = "background";
export const AIRCRAFTS = "aircrafts";
export const SHIPS = "ships";
export const TIME_ZONE = "timeZone";

const ALLOWED_TIME_ZONES = new Set(["utc", "browser"]);

const DEFAULT_SETTINGS = {
  [TIME_ZONE]: "utc", // "utc" or "browser"
  [VISIBILITY]: {
    [BACKGROUND]: {
      oilAndGasPlatforms: true,
      sarAndMilitary: true,
      territorialWaters: true,
    },
    [AIRCRAFTS]: {
      ngo: { point: true, track: true, trackWindow: 12 },
      state: { point: true, track: true, trackWindow: 12 },
      other: { point: true, track: true, trackWindow: 12 },
    },
    [SHIPS]: {
      ngo: { point: true, track: true, trackWindow: 36 },
      other: { point: true, track: true, trackWindow: 12 },
    },
  },
};

function sanitizeSettings(defaults, saved) {
  if (isObject(defaults)) {
    const result = {};
    const savedObject = isObject(saved) ? saved : {};

    for (const key of Object.keys(defaults)) {
      result[key] = sanitizeSettings(defaults[key], savedObject[key]);
    }

    return result;
  }

  if (typeof defaults === "number") {
    return Number.isFinite(saved) && saved > 0 ? saved : defaults;
  }

  if (ALLOWED_TIME_ZONES.has(defaults)) {
    return ALLOWED_TIME_ZONES.has(saved) ? saved : defaults;
  }

  if (typeof saved === typeof defaults) {
    return saved;
  }

  return defaults;
}

class SettingsProvider {
  constructor() {
    this._defaults = clone(DEFAULT_SETTINGS);
    this._settings = clone(this._defaults);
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
        this._settings = sanitizeSettings(this._defaults, savedSettings);
        const savedBackground = savedSettings?.visibility?.background || {};
        for (const [key, value] of Object.entries(savedBackground)) {
          if (typeof value === "boolean") this._settings.visibility.background[key] = value;
        }
      } catch (e) {
        console.error("Failed to load settings", e);
        this._settings = clone(this._defaults);
      }
    }
    this.save();
  }

  registerBackgroundLayers(layers) {
    for (const layer of layers) {
      const defaults = this._defaults.visibility.background;
      if (hasOwn(defaults, layer.id)) continue;
      defaults[layer.id] = Boolean(layer.default_visible);
      if (typeof this._settings.visibility.background[layer.id] !== "boolean") {
        this._settings.visibility.background[layer.id] = defaults[layer.id];
      }
    }
    this.save();
  }

  save() {
    localStorage.setItem(SETTINGS_KEY, JSON.stringify(this._settings));
  }

  get() {
    return clone(this._settings);
  }

  set(key, value, origin = null) {
    const keys = key.split(".");
    const defaultValue = this.getDefaultValue(keys);

    if (defaultValue === undefined) {
      console.warn(`Ignoring unknown setting: ${key}`);
      return;
    }

    const sanitizedValue = sanitizeSettings(defaultValue, value);
    let current = this._settings;

    for (let i = 0; i < keys.length - 1; i++) {
      const k = keys[i];
      if (!current[k] || typeof current[k] !== "object") {
        current[k] = {};
      }
      current = current[k];
    }
    current[keys[keys.length - 1]] = sanitizedValue;

    this.save();
    eventBus.dispatch(
      "settings:updated",
      { keys, value: sanitizedValue },
      origin,
    );
  }

  getDefaultValue(keys) {
    let current = this._defaults;

    for (const key of keys) {
      if (!isObject(current) || !hasOwn(current, key)) {
        return undefined;
      }

      current = current[key];
    }

    return current;
  }
}

export const settingsProvider = new SettingsProvider();
