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
    this.measurements = [];
    this.activeMeasurement = null;
    this.lastHoveredPoint = null;
    this.nextMeasurementId = 1;

    this.onToggle = (e) => {
      const { lngLat, clean } = e.detail;
      this.toggleMeasurement(lngLat, clean);
    };
    eventBus.on("measurement:toggle", this.onToggle);
    this.onClear = () => {
      this.clearMeasurement();
    };
    eventBus.on("measurement:clear", this.onClear);
    this.onFinish = () => {
      this.finishMeasurement();
    };
    eventBus.on("measurement:finish", this.onFinish);
    this.onDeletePoint = (e) => {
      const { measurementId, pointIndex } = e.detail;
      this.deletePoint(measurementId, pointIndex);
    };
    eventBus.on("measurement:delete_point", this.onDeletePoint);
    this.onDelete = (e) => {
      const { measurementId } = e.detail;
      this.deleteMeasurement(measurementId);
    };
    eventBus.on("measurement:delete", this.onDelete);

    this.onClick = (e) => {
      if (this.measurementMode) {
        this.toggleMeasurement(e.lngLat);
      }
    };
    this.map.on("click", this.onClick);
    this.onDoubleClick = (e) => {
      if (this.measurementMode) {
        e.preventDefault?.();
        this.finishMeasurement();
      }
    };
    this.map.on("dblclick", this.onDoubleClick);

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
    eventBus.off("measurement:finish", this.onFinish);
    eventBus.off("measurement:delete_point", this.onDeletePoint);
    eventBus.off("measurement:delete", this.onDelete);
    if (this.map) {
      this.map.off("click", this.onClick);
      this.map.off("dblclick", this.onDoubleClick);
      this.map.off("mousemove", this.onMouseMove);
      this.map.off("style.load", this.onStyleLoad);
    }
    window.removeEventListener("keydown", this.onKeyDown);
  }

  getDistanceText(distance, bearing = 0) {
    return (
      distance.toFixed(1) +
      " km\n" +
      (distance * 0.539957).toFixed(1) +
      " nm\n" +
      bearing.toFixed(0) +
      "°"
    );
  }

  getTotalDistanceText(distance) {
    return (
      "Total:\n" +
      distance.toFixed(1) +
      " km\n" +
      (distance * 0.539957).toFixed(1) +
      " nm"
    );
  }

  calculateDistance(lat1, lon1, lat2, lon2) {
    return calculateDistance(lat1, lon1, lat2, lon2);
  }

  getMeasurementPaint() {
    return getMeasurementStyles(getThemeIsDark());
  }

  createMeasurement(points = []) {
    return {
      id: `measurement-${this.nextMeasurementId++}`,
      points,
    };
  }

  showMeasurementHelp() {
    eventBus.dispatch("notification:show", {
      message:
        "Measurement started.<br>Click or tap to add points. <br>Double-click or long-press the map and choose 'Finish measurement' to close it.",
      type: "info",
      sticky: true,
      id: "measurement-help",
      allowHtml: true,
    });
  }

  hideMeasurementHelp() {
    eventBus.dispatch("notification:hide", { id: "measurement-help" });
  }

  ensureMeasurementLayers() {
    const paint = this.getMeasurementPaint();

    this.ensureSource("measure-points");
    this.ensureSource("measure-line");
    this.ensureSource("measure-text");

    this.ensureLayer("measure-line-layer", {
      type: "line",
      source: "measure-line",
      layout: {
        "line-join": "round",
        "line-cap": "round",
      },
      paint: paint.line,
    });

    this.ensureLayer("measure-points-layer", {
      id: "measure-points-layer",
      type: "circle",
      source: "measure-points",
      paint: {
        ...paint.point,
        "circle-radius": [
          "case",
          ["==", ["get", "pointRole"], "intermediate"],
          4.5,
          5.4,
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

  renderMeasurements() {
    if (!this.hasMeasurement()) {
      this.removeMeasurementLayers();
      return;
    }

    this.ensureMeasurementLayers();

    const pointFeatures = [];
    const lineFeatures = [];
    const textFeatures = [];
    const measurements = this.getRenderableMeasurements();

    measurements.forEach((measurement) => {
      measurement.points.forEach((point, pointIndex) => {
        pointFeatures.push({
          type: "Feature",
          properties: {
            measurementId: measurement.id,
            pointIndex,
            pointRole: this.getPointRole(measurement.points, pointIndex),
          },
          geometry: {
            type: "Point",
            coordinates: [point.lng, point.lat],
          },
        });
      });

      if (measurement.points.length >= 2) {
        lineFeatures.push({
          type: "Feature",
          properties: {
            measurementId: measurement.id,
          },
          geometry: {
            type: "LineString",
            coordinates: measurement.points.map((point) => [
              point.lng,
              point.lat,
            ]),
          },
        });

        this.addSegmentLabels(textFeatures, measurement);
        this.addTotalLabel(textFeatures, measurement);
      }
    });

    this.map.getSource("measure-points").setData({
      type: "FeatureCollection",
      features: pointFeatures,
    });
    this.map.getSource("measure-line").setData({
      type: "FeatureCollection",
      features: lineFeatures,
    });
    this.map.getSource("measure-text").setData({
      type: "FeatureCollection",
      features: textFeatures,
    });
  }

  getRenderableMeasurements() {
    const measurements = [...this.measurements];

    if (this.activeMeasurement) {
      const points = [...this.activeMeasurement.points];
      const lastPoint = points[points.length - 1];

      if (
        lastPoint &&
        this.lastHoveredPoint &&
        !this.samePoint(lastPoint, this.lastHoveredPoint)
      ) {
        points.push(this.lastHoveredPoint);
      }

      measurements.push({
        ...this.activeMeasurement,
        points,
      });
    }

    return measurements;
  }

  getPointRole(points, pointIndex) {
    if (pointIndex === 0 || pointIndex === points.length - 1) {
      return "endpoint";
    }

    return "intermediate";
  }

  addSegmentLabels(textFeatures, measurement) {
    measurement.points.slice(1).forEach((point, index) => {
      const startPoint = measurement.points[index];
      const endPoint = point;
      const distance = this.calculateDistance(
        startPoint.lat,
        startPoint.lng,
        endPoint.lat,
        endPoint.lng,
      );
      const bearing = calculateHeading(
        startPoint.lat,
        startPoint.lng,
        endPoint.lat,
        endPoint.lng,
      );

      textFeatures.push({
        type: "Feature",
        properties: {
          measurementId: measurement.id,
          segmentIndex: index,
          labelType: "segment",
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
    });
  }

  addTotalLabel(textFeatures, measurement) {
    if (measurement.points.length < 3) return;

    const totalDistance = measurement.points
      .slice(1)
      .reduce((total, point, index) => {
        const startPoint = measurement.points[index];
        return (
          total +
          this.calculateDistance(
            startPoint.lat,
            startPoint.lng,
            point.lat,
            point.lng,
          )
        );
      }, 0);
    const lastPoint = measurement.points[measurement.points.length - 1];

    textFeatures.push({
      type: "Feature",
      properties: {
        measurementId: measurement.id,
        labelType: "total",
        distance: this.getTotalDistanceText(totalDistance),
      },
      geometry: {
        type: "Point",
        coordinates: [lastPoint.lng, lastPoint.lat],
      },
    });
  }

  hasMeasurement() {
    return (
      this.measurementMode ||
      this.measurements.length > 0 ||
      !!this.activeMeasurement
    );
  }

  clearMeasurement() {
    this.removeMeasurementLayers();
    this.measurementMode = false;
    this.measurements = [];
    this.activeMeasurement = null;
    this.lastHoveredPoint = null;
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
  }

  toggleMeasurement(lngLat, clean = false) {
    if (clean) {
      this.clearMeasurement();
    }

    if (!this.measurementMode) {
      this.measurementMode = true;
      this.activeMeasurement = this.createMeasurement([lngLat]);
      this.lastHoveredPoint = null;

      this.map.on("mousemove", this.onMouseMove);
      this.map._canvasContainer.classList.add("!cursor-crosshair");
      this.showMeasurementHelp();
    } else {
      this.activeMeasurement.points.push(lngLat);
      this.lastHoveredPoint = lngLat;
    }

    this.renderMeasurements();
  }

  finishMeasurement() {
    if (!this.activeMeasurement) return;

    this.removeTrailingDuplicatePoint(this.activeMeasurement.points);

    if (this.activeMeasurement.points.length >= 2) {
      this.measurements.push(this.activeMeasurement);
    }

    this.activeMeasurement = null;
    this.lastHoveredPoint = null;
    this.measurementMode = false;
    this.map.off("mousemove", this.onMouseMove);
    this.map._canvasContainer.classList.remove("!cursor-crosshair");
    this.hideMeasurementHelp();
    this.renderMeasurements();
  }

  deletePoint(measurementId, pointIndex) {
    const index = this.measurements.findIndex(
      (measurement) => measurement.id === measurementId,
    );

    if (index !== -1) {
      const measurement = this.measurements[index];
      measurement.points.splice(Number(pointIndex), 1);

      if (measurement.points.length < 2) {
        this.measurements.splice(index, 1);
      }

      this.renderMeasurements();
      return;
    }

    if (this.activeMeasurement?.id === measurementId) {
      this.activeMeasurement.points.splice(Number(pointIndex), 1);

      if (this.activeMeasurement.points.length === 0) {
        this.activeMeasurement = null;
        this.measurementMode = false;
        this.map.off("mousemove", this.onMouseMove);
        this.map._canvasContainer.classList.remove("!cursor-crosshair");
      }

      this.renderMeasurements();
    }
  }

  deleteMeasurement(measurementId) {
    const index = this.measurements.findIndex(
      (measurement) => measurement.id === measurementId,
    );

    if (index !== -1) {
      this.measurements.splice(index, 1);
      this.renderMeasurements();
      return;
    }

    if (this.activeMeasurement?.id === measurementId) {
      this.activeMeasurement = null;
      this.lastHoveredPoint = null;
      this.measurementMode = false;
      this.map.off("mousemove", this.onMouseMove);
      this.map._canvasContainer.classList.remove("!cursor-crosshair");
      this.hideMeasurementHelp();
      this.renderMeasurements();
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

  ensureSource(name) {
    if (!this.map.getSource(name)) {
      this.map.addSource(name, {
        type: "geojson",
        data: this.emptyFeatureCollection(),
      });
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
    this.renderMeasurements();
  }

  updateTempMeasurement(e) {
    if (!this.measurementMode) return;
    this.lastHoveredPoint = e.lngLat;
    this.renderMeasurements();
  }

  emptyFeatureCollection() {
    return {
      type: "FeatureCollection",
      features: [],
    };
  }

  removeTrailingDuplicatePoint(points) {
    while (
      points.length >= 2 &&
      this.samePoint(points[points.length - 1], points[points.length - 2])
    ) {
      points.pop();
    }
  }

  samePoint(a, b) {
    if (!a || !b) return false;
    return (
      Math.abs(a.lng - b.lng) < 0.000001 && Math.abs(a.lat - b.lat) < 0.000001
    );
  }
}
