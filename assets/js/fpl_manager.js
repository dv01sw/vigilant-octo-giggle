import { getLayerStyles } from "./map_layer_styles.js";
import { eventBus } from "./event_bus.js";
import { parseFPL } from "./fpl_parser.js";
import { loadFile } from "./file_tools.js";

const FPL_STORAGE_KEY = "fpl_data";

export class FPLManager {
  constructor(map) {
    this.map = map;
    this.feature = null;

    this.onImport = () => {
      loadFile((content) => {
        const feature = parseFPL(content);
        if (feature) {
          this.updateFplLayer(feature);
        } else {
          alert("Could not parse FPL file.");
        }
      }, ".fpl, .xml");
    };

    this.onClear = () => this.clearFplLayer();

    eventBus.on("fpl:import", this.onImport);
    eventBus.on("fpl:clear", this.onClear);
  }

  destroy() {
    eventBus.off("fpl:import", this.onImport);
    eventBus.off("fpl:clear", this.onClear);
  }

  initialize(isDark) {
    this.addFplLayer(isDark);
    this.loadFpl();
  }

  addFplLayer(isDark) {
    if (!this.map.getSource("fpl-track")) {
      this.map.addSource("fpl-track", {
        type: "geojson",
        data: {
          type: "FeatureCollection",
          features: [],
        },
      });
    }

    if (!this.map.getLayer("fpl-track-layer")) {
      const { fplLayer } = getLayerStyles(isDark, window.layerStates);
      this.map.addLayer(fplLayer);
    }
  }

  updateFplLayer(feature) {
    this.feature = feature;
    if (this.map.getSource("fpl-track")) {
      this.map.getSource("fpl-track").setData({
        type: "FeatureCollection",
        features: feature ? [feature] : [],
      });
      document
        .getElementById("clear-fpl-btn")
        .classList.toggle("hidden", !feature);
      this.saveFpl();
    }
  }

  clearFplLayer() {
    this.updateFplLayer(null);
  }

  saveFpl() {
    if (this.feature) {
      localStorage.setItem(FPL_STORAGE_KEY, JSON.stringify(this.feature));
    } else {
      localStorage.removeItem(FPL_STORAGE_KEY);
    }
  }

  loadFpl() {
    const savedFpl = localStorage.getItem(FPL_STORAGE_KEY);
    if (savedFpl) {
      try {
        const feature = JSON.parse(savedFpl);
        this.updateFplLayer(feature);
      } catch (e) {
        console.error("Error loading FPL data from localStorage", e);
        localStorage.removeItem(FPL_STORAGE_KEY);
      }
    }
  }
}
