/** @jest-environment jsdom */

import { MeasurementTools } from "../js/measurement_tools.js";
import { eventBus } from "../js/event_bus.js";

describe("MeasurementTools", () => {
  let mockMap;
  let canvasContainer;
  let sources;
  let layers;

  beforeEach(() => {
    document.body.innerHTML = "";
    sources = new Map();
    layers = new Set();
    canvasContainer = {
      classList: {
        add: jest.fn(),
        remove: jest.fn(),
      },
    };

    mockMap = {
      _canvasContainer: canvasContainer,
      on: jest.fn(),
      off: jest.fn(),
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

  it("clears a completed measurement via the event bus", () => {
    const tools = new MeasurementTools(mockMap);

    tools.toggleMeasurement({ lng: 10, lat: 20 });
    tools.toggleMeasurement({ lng: 11, lat: 21 });

    expect(tools.hasMeasurement()).toBe(true);

    eventBus.dispatch("measurement:clear");

    expect(tools.hasMeasurement()).toBe(false);
    expect(mockMap.removeLayer).toHaveBeenCalledWith("measure-points-layer");
    expect(mockMap.removeSource).toHaveBeenCalledWith("measure-points");

    tools.destroy();
  });

  it("uses the stored mousemove handler during cleanup", () => {
    const tools = new MeasurementTools(mockMap);

    tools.toggleMeasurement({ lng: 10, lat: 20 });
    expect(mockMap.on).toHaveBeenCalledWith("mousemove", tools.onMouseMove);

    tools.clearMeasurement();

    expect(mockMap.off).toHaveBeenCalledWith("mousemove", tools.onMouseMove);

    tools.destroy();
  });
});
