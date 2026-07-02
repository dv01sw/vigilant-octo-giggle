/** @jest-environment jsdom */

import { ContextMenuTools } from "../js/context_menu_tools.js";
import { eventBus } from "../js/event_bus.js";

describe("ContextMenuTools", () => {
  let container;
  let mockMap;

  beforeEach(() => {
    document.body.innerHTML = "";
    container = document.createElement("div");
    document.body.appendChild(container);
    window.measurementTools = {
      hasMeasurement: jest.fn(() => true),
      measurementMode: false,
    };
    navigator.clipboard = {
      writeText: jest.fn(() => Promise.resolve()),
    };

    mockMap = {
      getContainer: jest.fn(() => container),
      on: jest.fn(),
      off: jest.fn(),
      getLayer: jest.fn((layer) =>
        [
          "measure-points-layer",
          "measure-line-layer",
          "measure-text-layer",
        ].includes(layer)
      ),
      queryRenderedFeatures: jest.fn(() => [
        {
          properties: {
            measurementId: "measurement-1",
          },
        },
      ]),
    };
  });

  afterEach(() => {
    delete window.measurementTools;
  });

  it("clears only the measurement under the cursor", () => {
    const dispatchSpy = jest.spyOn(eventBus, "dispatch");
    const tools = new ContextMenuTools(mockMap);

    tools.showMenu({
      point: { x: 20, y: 30 },
      lngLat: { lng: 10, lat: 20 },
    });

    const clearItem = Array.from(tools.contextMenu.children).find((item) =>
      item.textContent.includes("Clear measurement")
    );
    clearItem.click();

    expect(dispatchSpy).toHaveBeenCalledWith("measurement:delete", {
      measurementId: "measurement-1",
    });
    expect(dispatchSpy).not.toHaveBeenCalledWith("measurement:clear");

    dispatchSpy.mockRestore();
    tools.destroy();
  });
});
