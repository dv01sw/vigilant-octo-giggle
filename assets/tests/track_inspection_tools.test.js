/** @jest-environment jsdom */

import { TrackInspection } from "../js/track_inspection_tools.js";
import { eventBus } from "../js/event_bus.js";
import mapboxgl from "mapbox-gl";

jest.mock("mapbox-gl", () => ({
  __esModule: true,
  default: {
    Popup: jest.fn(() => ({
      setLngLat: jest.fn().mockReturnThis(),
      setOffset: jest.fn().mockReturnThis(),
      setHTML: jest.fn().mockReturnThis(),
      addClassName: jest.fn().mockReturnThis(),
      addTo: jest.fn().mockReturnThis(),
      remove: jest.fn(),
    })),
  },
}));

describe("TrackInspection", () => {
  let mockMap;
  let popupMock;
  // Kept separately: pixelAlignPopup wraps the popup's setHTML.
  let popupSetHTML;

  const buildInspection = () =>
    new TrackInspection(mockMap, {
      tracksData: {
        vessel: {
          id: "vessel",
          name: "Test Vessel",
          positions: [
            [100, 35.0, 12.0],
            [90, 35.1, 12.1],
          ],
        },
      },
    });

  beforeEach(() => {
    popupSetHTML = jest.fn().mockReturnThis();
    popupMock = {
      setLngLat: jest.fn().mockReturnThis(),
      setOffset: jest.fn().mockReturnThis(),
      setHTML: popupSetHTML,
      addClassName: jest.fn().mockReturnThis(),
      addTo: jest.fn().mockReturnThis(),
      remove: jest.fn(),
    };

    mapboxgl.Popup.mockImplementation(() => popupMock);

    Object.defineProperty(window.navigator, "maxTouchPoints", {
      configurable: true,
      value: 1,
    });

    mockMap = {
      addSource: jest.fn(),
      addLayer: jest.fn(),
      getSource: jest.fn(() => ({ setData: jest.fn() })),
      getLayer: jest.fn(() => true),
      removeLayer: jest.fn(),
      removeSource: jest.fn(),
      on: jest.fn(),
      off: jest.fn(),
      dragPan: {
        isEnabled: jest.fn(() => true),
        disable: jest.fn(),
        enable: jest.fn(),
      },
    };
  });

  it("disables drag pan for touch inspection and restores it on reset", () => {
    const inspection = buildInspection();

    inspection.start(inspection.dataManager.tracksData.vessel);

    expect(mockMap.dragPan.disable).toHaveBeenCalled();

    inspection.reset();

    expect(mockMap.dragPan.enable).toHaveBeenCalled();
  });

  it("resets touch inspection when its sticky notification is closed", () => {
    const inspection = buildInspection();

    inspection.start(inspection.dataManager.tracksData.vessel);
    eventBus.dispatch("notification:closed", {
      id: "track-inspection-notification",
    });

    expect(inspection.active).toBe(false);
    expect(mockMap.off).toHaveBeenCalledWith("touchmove", inspection.moveHandler);
    expect(mockMap.removeLayer).toHaveBeenCalledWith("inspection-point");
    expect(mockMap.dragPan.enable).toHaveBeenCalled();
  });

  it("updates the popup when touch scrubbing across a track", () => {
    const pointSource = { setData: jest.fn() };
    mockMap.getSource = jest.fn((name) => {
      if (name === "inspection-point") return pointSource;
      return { setData: jest.fn() };
    });

    const inspection = buildInspection();

    inspection.start(inspection.dataManager.tracksData.vessel);
    inspection.onMove({ lngLat: { lng: 12.05, lat: 35.05 } });

    expect(pointSource.setData).toHaveBeenCalled();
    expect(popupSetHTML).toHaveBeenCalled();
  });
});
