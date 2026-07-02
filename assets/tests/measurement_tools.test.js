/** @jest-environment jsdom */

import { MeasurementTools } from "../js/measurement_tools.js";
import { eventBus } from "../js/event_bus.js";

describe("MeasurementTools", () => {
  let mockMap;
  let canvasContainer;
  let sources;
  let layers;
  let eventHandlers;

  beforeEach(() => {
    document.body.innerHTML = "";
    sources = new Map();
    layers = new Set();
    eventHandlers = new Map();
    window.matchMedia = jest.fn(() => ({
      matches: false,
      addEventListener: jest.fn(),
      removeEventListener: jest.fn(),
    }));
    canvasContainer = {
      classList: {
        add: jest.fn(),
        remove: jest.fn(),
      },
    };

    mockMap = {
      _canvasContainer: canvasContainer,
      on: jest.fn((event, handler) => {
        eventHandlers.set(event, handler);
      }),
      off: jest.fn((event, handler) => {
        if (eventHandlers.get(event) === handler) {
          eventHandlers.delete(event);
        }
      }),
      addSource: jest.fn((name, config) => {
        const source = {
          _data: config.data,
          setData: jest.fn((data) => {
            source._data = data;
          }),
        };
        sources.set(name, source);
      }),
      getSource: jest.fn((name) => sources.get(name)),
      removeSource: jest.fn((name) => {
        sources.delete(name);
      }),
      addLayer: jest.fn((layer) => {
        layers.add(layer.id);
      }),
      getLayer: jest.fn((name) => layers.has(name)),
      removeLayer: jest.fn((name) => {
        layers.delete(name);
      }),
    };
  });

  const point = (lng, lat) => ({ lng, lat });
  const sourceData = (name) => sources.get(name)._data;

  function startAndFinish(tools, points) {
    points.forEach((lngLat) => tools.toggleMeasurement(lngLat));
    tools.finishMeasurement();
  }

  it("adds multiple points to one measurement and labels each segment plus the total", () => {
    const tools = new MeasurementTools(mockMap);

    startAndFinish(tools, [point(10, 20), point(11, 21), point(12, 21)]);

    expect(tools.measurements).toHaveLength(1);
    expect(sourceData("measure-points").features).toHaveLength(3);
    expect(sourceData("measure-points").features.map((feature) => feature.properties.pointRole))
      .toEqual(["endpoint", "intermediate", "endpoint"]);
    expect(sourceData("measure-line").features[0].geometry.coordinates).toEqual([
      [10, 20],
      [11, 21],
      [12, 21],
    ]);

    const labels = sourceData("measure-text").features;
    expect(labels.filter((feature) => feature.properties.labelType === "segment")).toHaveLength(2);
    expect(labels.filter((feature) => feature.properties.labelType === "total")).toHaveLength(1);
    expect(labels.every((feature) => feature.properties.distance.includes("km"))).toBe(true);
    expect(labels.filter((feature) => feature.properties.labelType === "segment")
      .every((feature) => feature.properties.distance.includes("°"))).toBe(true);
    const totalLabel = labels.find((feature) => feature.properties.labelType === "total");
    expect(totalLabel.properties.distance).toContain("Total:");
    expect(totalLabel.properties.distance.includes("°")).toBe(false);

    tools.destroy();
  });

  it("keeps existing label data until replacement labels are ready", () => {
    const tools = new MeasurementTools(mockMap);

    tools.toggleMeasurement(point(10, 20));
    tools.toggleMeasurement(point(11, 21));
    const textSource = sources.get("measure-text");
    textSource.setData.mockClear();

    tools.toggleMeasurement(point(12, 21));

    expect(textSource.setData).not.toHaveBeenCalledWith({
      type: "FeatureCollection",
      features: [],
    });
    expect(sourceData("measure-text").features).toHaveLength(3);

    tools.destroy();
  });

  it("shows permanent measurement help with a line break", () => {
    const dispatchSpy = jest.spyOn(eventBus, "dispatch");
    const tools = new MeasurementTools(mockMap);

    tools.toggleMeasurement(point(10, 20));

    expect(dispatchSpy).toHaveBeenCalledWith("notification:show", {
      message:
        "Measurement started.<br>Click or tap to add points. <br>Double-click or long-press the map and choose 'Finish measurement' to close it.",
      type: "info",
      sticky: true,
      id: "measurement-help",
      allowHtml: true,
    });

    dispatchSpy.mockRestore();
    tools.destroy();
  });

  it("does not show a duplicate total label for a two point measurement", () => {
    const tools = new MeasurementTools(mockMap);

    startAndFinish(tools, [point(10, 20), point(11, 21)]);

    const labels = sourceData("measure-text").features;
    expect(labels).toHaveLength(1);
    expect(labels[0].properties.labelType).toBe("segment");
    expect(labels[0].properties.distance).toContain("°");

    tools.destroy();
  });

  it("creates multiple completed measurements without clearing the previous one", () => {
    const tools = new MeasurementTools(mockMap);

    startAndFinish(tools, [point(10, 20), point(11, 21)]);
    startAndFinish(tools, [point(12, 22), point(13, 23)]);

    expect(tools.measurements).toHaveLength(2);
    expect(sourceData("measure-points").features).toHaveLength(4);
    expect(sourceData("measure-line").features).toHaveLength(2);
    expect(sourceData("measure-text").features).toHaveLength(2);

    tools.destroy();
  });

  it("finishes an active measurement via the event bus", () => {
    const tools = new MeasurementTools(mockMap);

    tools.toggleMeasurement(point(10, 20));
    tools.toggleMeasurement(point(11, 21));
    eventBus.dispatch("measurement:finish");

    expect(tools.measurementMode).toBe(false);
    expect(tools.activeMeasurement).toBe(null);
    expect(tools.measurements).toHaveLength(1);
    expect(mockMap.off).toHaveBeenCalledWith("mousemove", tools.onMouseMove);

    tools.destroy();
  });

  it("hides measurement help after finishing", () => {
    const dispatchSpy = jest.spyOn(eventBus, "dispatch");
    const tools = new MeasurementTools(mockMap);

    tools.toggleMeasurement(point(10, 20));
    tools.toggleMeasurement(point(11, 21));
    tools.finishMeasurement();

    expect(dispatchSpy).toHaveBeenCalledWith("notification:hide", {
      id: "measurement-help",
    });

    dispatchSpy.mockRestore();
    tools.destroy();
  });

  it("deletes a middle point and reconnects the surrounding points", () => {
    const tools = new MeasurementTools(mockMap);

    startAndFinish(tools, [point(10, 20), point(11, 21), point(12, 22)]);
    const measurementId = tools.measurements[0].id;

    eventBus.dispatch("measurement:delete_point", {
      measurementId,
      pointIndex: 1,
    });

    expect(tools.measurements[0].points).toEqual([point(10, 20), point(12, 22)]);
    expect(sourceData("measure-line").features[0].geometry.coordinates).toEqual([
      [10, 20],
      [12, 22],
    ]);
    expect(sourceData("measure-text").features).toHaveLength(1);

    tools.destroy();
  });

  it("removes a measurement when point deletion leaves fewer than two points", () => {
    const tools = new MeasurementTools(mockMap);

    startAndFinish(tools, [point(10, 20), point(11, 21)]);
    const measurementId = tools.measurements[0].id;

    tools.deletePoint(measurementId, 0);

    expect(tools.measurements).toHaveLength(0);
    expect(sources.has("measure-points")).toBe(false);
    expect(sources.has("measure-line")).toBe(false);
    expect(sources.has("measure-text")).toBe(false);

    tools.destroy();
  });

  it("deletes only the targeted completed measurement via the event bus", () => {
    const tools = new MeasurementTools(mockMap);

    startAndFinish(tools, [point(10, 20), point(11, 21)]);
    startAndFinish(tools, [point(20, 30), point(21, 31)]);
    const targetId = tools.measurements[0].id;
    const remainingId = tools.measurements[1].id;

    eventBus.dispatch("measurement:delete", { measurementId: targetId });

    expect(tools.measurements).toHaveLength(1);
    expect(tools.measurements[0].id).toBe(remainingId);
    expect(sourceData("measure-points").features).toHaveLength(2);
    expect(sourceData("measure-line").features).toHaveLength(1);

    tools.destroy();
  });

  it("clears all measurements and active draft state via the event bus", () => {
    const tools = new MeasurementTools(mockMap);

    startAndFinish(tools, [point(10, 20), point(11, 21)]);
    tools.toggleMeasurement(point(12, 22));

    expect(tools.hasMeasurement()).toBe(true);

    eventBus.dispatch("measurement:clear");

    expect(tools.hasMeasurement()).toBe(false);
    expect(tools.measurements).toHaveLength(0);
    expect(tools.activeMeasurement).toBe(null);
    expect(mockMap.removeLayer).toHaveBeenCalledWith("measure-points-layer");
    expect(mockMap.removeSource).toHaveBeenCalledWith("measure-points");

    tools.destroy();
  });

  it("uses the stored mousemove handler during cleanup", () => {
    const tools = new MeasurementTools(mockMap);

    tools.toggleMeasurement(point(10, 20));
    expect(mockMap.on).toHaveBeenCalledWith("mousemove", tools.onMouseMove);

    tools.clearMeasurement();

    expect(mockMap.off).toHaveBeenCalledWith("mousemove", tools.onMouseMove);

    tools.destroy();
  });

  it("restores completed measurements after the map style reloads", () => {
    const tools = new MeasurementTools(mockMap);

    startAndFinish(tools, [point(10, 20), point(11, 21), point(12, 22)]);
    startAndFinish(tools, [point(20, 30), point(21, 31)]);

    sources.clear();
    layers.clear();

    eventHandlers.get("style.load")();

    expect(tools.hasMeasurement()).toBe(true);
    expect(mockMap.addSource).toHaveBeenCalledWith(
      "measure-points",
      expect.objectContaining({ type: "geojson" })
    );
    expect(mockMap.addSource).toHaveBeenCalledWith(
      "measure-line",
      expect.objectContaining({ type: "geojson" })
    );
    expect(mockMap.addSource).toHaveBeenCalledWith(
      "measure-text",
      expect.objectContaining({ type: "geojson" })
    );
    expect(sourceData("measure-points").features).toHaveLength(5);
    expect(sourceData("measure-line").features).toHaveLength(2);

    tools.destroy();
  });

  it("renders a temporary segment while drafting", () => {
    const tools = new MeasurementTools(mockMap);

    tools.toggleMeasurement(point(10, 20));
    eventHandlers.get("mousemove")({ lngLat: point(11, 21) });

    expect(tools.activeMeasurement.points).toEqual([point(10, 20)]);
    expect(sourceData("measure-line").features[0].geometry.coordinates).toEqual([
      [10, 20],
      [11, 21],
    ]);
    expect(sourceData("measure-text").features).toHaveLength(1);

    tools.destroy();
  });
});
