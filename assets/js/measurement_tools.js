import {
  calculateDistance,
  calculateHeading,
} from "./geospatial_calculations.js";
import { eventBus } from "./event_bus.js";
import { getThemeIsDark } from "./theme.js";
import { getMeasurementStyles } from "./map_layer_styles.js";

export class MeasurementTools {
  constructor(map) {
    this.map = map;
    this.measurementMode = false;
    this.measurementPoints = [];
    this.lastHoveredPoint = null;

    this.onToggle = (e) => {
      const { lngLat, clean } = e.detail;
      this.toggleMeasurement(lngLat, clean);
    };
    eventBus.on("measurement:toggle", this.onToggle);
    this.onClear = () => {
      this.clearMeasurement();
    };
    eventBus.on("measurement:clear", this.onClear);

    this.onClick = (e) => {
      if (this.measurementMode) {
        this.toggleMeasurement(e.lngLat);
        this.measurementMode = false;
      }
    };
    // Add click handler to map
    this.map.on("click", this.onClick);

    this.onMouseMove = this.updateTempMeasurement.bind(this);
    this.onStyleLoad = this.restoreMeasurement.bind(this);
    this.map.on("style.load", this.onStyleLoad);
    this.onKeyDown = (e) => {
      if (e.key === "Escape" && this.hasMeasurement()) {
        this.clearMeasurement();
      }
    };
    window.addEventListener("keydown", this.onKeyDown);
  }

  destroy() {
    eventBus.off("measurement:toggle", this.onToggle);
    eventBus.off("measurement:clear", this.onClear);
    if (this.map) {
      this.map.off("click", this.onClick);
      this.map.off("mousemove", this.onMouseMove);
      this.map.off("style.load", this.onStyleLoad);
    }
    window.removeEventListener("keydown", this.onKeyDown);
  }

  getDistanceText(distance, bearing = 0) {
    return (
      distance.toFixed(1) + " km\n" +
      (distance * 0.539957).toFixed(1) + " nm\n" +
      bearing.toFixed(0) + "°"
    );
  }

  calculateDistance(lat1, lon1, lat2, lon2) {
    return calculateDistance(lat1, lon1, lat2, lon2);
  }

  getMeasurementPaint() {
    return getMeasurementStyles(getThemeIsDark());
  }

  addMeasurePoint(lngLat) {
    const paint = this.getMeasurementPaint();

    // Initialize measurement points source if needed
    if (!this.map.getSource("measure-points")) {
      this.map.addSource("measure-points", {
        type: "geojson",
        data: {
          type: "FeatureCollection",
          features: [],
        },
      });

      this.map.addLayer({
        id: "measure-points-layer",
        type: "circle",
        source: "measure-points",
        paint: paint.point,
      });
    }

    // Add point to measurement source
    const source = this.map.getSource("measure-points");
    const data = source._data;
    data.features.push({
      type: "Feature",
      properties: {},
      geometry: {
        type: "Point",
        coordinates: [lngLat.lng, lngLat.lat],
      },
    });
    source.setData(data);
  }

  renderMeasurementLine(startPoint, endPoint) {
    const paint = this.getMeasurementPaint();
    const distance = this.calculateDistance(
      startPoint.lat,
      startPoint.lng,
      endPoint.lat,
      endPoint.lng
    );
    const bearing = calculateHeading(
      startPoint.lat,
      startPoint.lng,
      endPoint.lat,
      endPoint.lng
    );

    this.updateSource("measure-line", {
      type: "Feature",
      properties: {},
      geometry: {
        type: "LineString",
        coordinates: [
          [startPoint.lng, startPoint.lat],
          [endPoint.lng, endPoint.lat],
        ],
      },
    });

    this.ensureLayer("measure-line-layer", {
      type: "line",
      source: "measure-line",
      layout: {
        "line-join": "round",
        "line-cap": "round",
      },
      paint: paint.line,
    });

    this.updateSource("measure-text", {
      type: "Feature",
      properties: {
        distance: this.getDistanceText(distance, bearing),
      },
      geometry: {
        type: "Point",
        coordinates: [
          (startPoint.lng + endPoint.lng) / 2,
          (startPoint.lat + endPoint.lat) / 2,
        ],
      },
    });

    this.ensureLayer("measure-text-layer", {
      type: "symbol",
      source: "measure-text",
      layout: {
        "text-field": ["get", "distance"],
        "text-size": 12,
        "text-offset": [0, 0.6],
        "text-anchor": "top",
      },
      paint: {
        ...paint.text,
      },
      "z-index": 1,
    });
  }

  hasMeasurement() {
    return this.measurementMode || this.measurementPoints.length > 0;
  }

  clearMeasurement() {
    this.removeMeasurementLayers();
    this.measurementMode = false;
    this.map._canvasContainer.classList.remove("!cursor-crosshair");
  }

  removeMeasurementLayers() {
    // Remove all measurement layers
    [
      "measure-text-layer",
      "measure-line-layer",
      "measure-points-layer",
    ].forEach((layer) => {
      if (this.map.getLayer(layer)) this.map.removeLayer(layer);
    });

    ["measure-text", "measure-line", "measure-points"].forEach((source) => {
      if (this.map.getSource(source)) this.map.removeSource(source);
    });

    // Reset state
    this.map.off("mousemove", this.onMouseMove);
    this.measurementPoints = [];
    this.lastHoveredPoint = null;
  }

  toggleMeasurement(lngLat, clean = false) {
    // Clean up any previous measurements
    if (clean) {
      this.removeMeasurementLayers();
    }

    if (!this.measurementMode) {
      this.measurementMode = true;
      this.measurementPoints = [lngLat];
      this.lastHoveredPoint = null;

      // Add first point marker
      this.addMeasurePoint(lngLat);

      // Add mouse move handler for dynamic line
      this.map.on("mousemove", this.onMouseMove);
      this.map._canvasContainer.classList.add("!cursor-crosshair");
    } else {
      // Second point - complete measurement
      this.measurementPoints.push(lngLat);
      this.lastHoveredPoint = lngLat;
      this.addMeasurePoint(lngLat);
      this.renderMeasurementLine(this.measurementPoints[0], lngLat);

      // Disable mouse move tracking
      this.map.off("mousemove", this.onMouseMove);
      this.map._canvasContainer.classList.remove("!cursor-crosshair");
      // Exit measurement mode after placing second marker
      this.measurementMode = false;
    }
  }

  updateSource(name, data) {
    if (!this.map.getSource(name)) {
      this.map.addSource(name, {
        type: "geojson",
        data: data,
      });
    } else {
      this.map.getSource(name).setData(data);
    }
  }

  ensureLayer(name, opts) {
    if (!this.map.getLayer(name)) {
      this.map.addLayer({
        id: name,
        ...opts,
      });
    }
  }

  restoreMeasurement() {
    if (!this.hasMeasurement()) return;

    this.measurementPoints.forEach((point) => this.addMeasurePoint(point));

    const startPoint = this.measurementPoints[0];
    const endPoint =
      this.measurementPoints[1] || (this.measurementMode ? this.lastHoveredPoint : null);

    if (startPoint && endPoint) {
      this.renderMeasurementLine(startPoint, endPoint);
    }
  }

  updateTempMeasurement(e) {
    if (!this.measurementMode) return;
    const startPoint = this.measurementPoints[0];
    const endPoint = e.lngLat;
    this.lastHoveredPoint = endPoint;
    this.renderMeasurementLine(startPoint, endPoint);
  }
}
