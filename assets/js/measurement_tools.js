import {
  calculateDistance,
  calculateHeading,
} from "./geospatial_calculations.js";
import { eventBus } from "./event_bus.js";

export class MeasurementTools {
  constructor(map) {
    this.map = map;
    this.measurementMode = false;
    this.measurementPoints = [];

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

  addMeasurePoint(lngLat) {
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
        paint: {
          "circle-radius": 6,
          "circle-color": "#071275",
          "circle-stroke-width": 2,
          "circle-stroke-color": "#FFFFFF",
        },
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
  }

  toggleMeasurement(lngLat, clean = false) {
    // Clean up any previous measurements
    if (clean) {
      this.removeMeasurementLayers();
    }

    if (!this.measurementMode) {
      this.measurementMode = true;
      this.measurementPoints = [lngLat];

      // Add first point marker
      this.addMeasurePoint(lngLat);

      // Add mouse move handler for dynamic line
      this.map.on("mousemove", this.onMouseMove);
      this.map._canvasContainer.classList.add("!cursor-crosshair");
    } else {
      // Second point - complete measurement
      this.measurementPoints.push(lngLat);
      this.addMeasurePoint(lngLat);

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

  updateTempMeasurement(e) {
    if (!this.measurementMode) return;
    const startPoint = this.measurementPoints[0];
    const endPoint = e.lngLat;
    const distance = this.calculateDistance(
      startPoint.lat,
      startPoint.lng,
      endPoint.lat,
      endPoint.lng
    );
    const bearing = calculateHeading(startPoint.lat, startPoint.lng, endPoint.lat, endPoint.lng);

    // Update or create temp line
    if (!this.tempLine) {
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
        paint: {
          "line-color": "#071275",
          "line-width": 1.5,
          "line-opacity": 0.7,
        },
      });
    }

    // Update text
    if (!this.tempText) {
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
          "text-color": "#000000",
          "text-halo-color": "#FFFFFF",
          "text-halo-width": 2,
        },
        "z-index": 1,
      });
    }
  }
}
