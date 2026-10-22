/** @jest-environment jsdom */

import { MarkerManager } from "../js/marker_manager.js";
import { Marker } from "mapbox-gl"; // Import Marker directly

// Mock localStorage
const localStorageMock = (() => {
  let store = {};
  return {
    getItem: jest.fn((key) => store[key] || null),
    setItem: jest.fn((key, value) => (store[key] = value.toString())),
    clear: jest.fn(() => (store = {})),
    removeItem: jest.fn((key) => delete store[key]),
  };
})();
Object.defineProperty(window, "localStorage", { value: localStorageMock });

// Mock createMapboxMarker (private function) by mocking mapbox-gl and its dependencies
// For testing purposes, we only need to mock the behavior relevant to the public functions
jest.mock("mapbox-gl", () => ({
  Marker: jest.fn((options) => ({
    setLngLat: jest.fn().mockReturnThis(),
    addTo: jest.fn().mockReturnThis(),
    remove: jest.fn(),
    getLngLat: jest.fn(() => ({ lat: 0, lng: 0 })), // Default mock
    getElement: jest.fn(() => options.element),
    setPopup: jest.fn().mockReturnThis(),
    getPopup: jest.fn(() => ({
      isOpen: jest.fn(() => false),
      setHTML: jest.fn(),
      setLngLat: jest.fn(),
      addTo: jest.fn(),
    })),
    togglePopup: jest.fn(),
  })),
  Popup: jest.fn(() => ({
    setHTML: jest.fn().mockReturnThis(),
    setLngLat: jest.fn().mockReturnThis(),
    addTo: jest.fn().mockReturnThis(),
    addClassName: jest.fn().mockReturnThis(),
    on: jest.fn(),
  })),
}));

let mockMap;

beforeEach(() => {
  localStorage.clear();
  jest.clearAllMocks();
  mockMap = {
    addSource: jest.fn(),
    getSource: jest.fn(() => ({ setData: jest.fn() })),
    addLayer: jest.fn(),
    getLayer: jest.fn(),
    removeLayer: jest.fn(),
    on: jest.fn(),
  };
});

describe("exportPositions", () => {
  it("should correctly export an array of markers to JSON", () => {
    const markerManager = new MarkerManager(mockMap);
    markerManager.tempMarkers = [
      {
        getLngLat: () => ({ lat: 10, lng: 20 }),
        getElement: () => ({
          getAttribute: (attr) =>
            ({
              color: "#FF0000",
              label: "Marker 1",
              "coordinates-string": "10, 20",
              "parser-index": "1",
            })[attr],
        }),
      },
      {
        getLngLat: () => ({ lat: 30, lng: 40 }),
        getElement: () => ({
          getAttribute: (attr) =>
            ({
              color: "#00FF00",
              label: "Marker 2",
              "coordinates-string": "30, 40",
              "parser-index": "0",
            })[attr],
        }),
      },
    ];

    const exportedJson = markerManager.exportPositions();
    const exportedData = JSON.parse(exportedJson);

    expect(exportedData.positions).toHaveLength(2);
    expect(exportedData.positions[0]).toEqual({
      id: "0",
      color: "#FF0000",
      label: "Marker 1",
      coordinatesString: "10, 20",
      parserIndex: 1,
      selectedPossibleCoordinates: [{ latLon: [10, 20], meta: {} }],
    });
    expect(exportedData.positions[1]).toEqual({
      id: "1",
      color: "#00FF00",
      label: "Marker 2",
      coordinatesString: "30, 40",
      parserIndex: 0,
      selectedPossibleCoordinates: [{ latLon: [30, 40], meta: {} }],
    });
    expect(exportedData).toHaveProperty("exportedAt");
  });

  it("should handle an empty array of markers", () => {
    const markerManager = new MarkerManager(mockMap);
    markerManager.tempMarkers = [];
    const exportedJson = markerManager.exportPositions();
    const exportedData = JSON.parse(exportedJson);

    expect(exportedData.positions).toHaveLength(0);
    expect(exportedData).toHaveProperty("exportedAt");
  });

  it("should handle sparse arrays with null entries", () => {
    const markerManager = new MarkerManager(mockMap);
    markerManager.tempMarkers = [
      {
        getLngLat: () => ({ lat: 10, lng: 20 }),
        getElement: () => ({
          getAttribute: (attr) =>
            ({
              color: "#FF0000",
              label: "Marker 1",
              "coordinates-string": "10, 20",
              "parser-index": "0",
            })[attr],
        }),
      },
      null,
      {
        getLngLat: () => ({ lat: 30, lng: 40 }),
        getElement: () => ({
          getAttribute: (attr) =>
            ({
              color: "#00FF00",
              label: "Marker 2",
              "coordinates-string": "30, 40",
              "parser-index": "1",
            })[attr],
        }),
      },
    ];

    const exportedJson = markerManager.exportPositions();
    const exportedData = JSON.parse(exportedJson);

    expect(exportedData.positions).toHaveLength(2);
    expect(exportedData.positions[0].id).toBe("0");
    expect(exportedData.positions[1].id).toBe("2");
    expect(exportedData).toHaveProperty("exportedAt");
  });
});

describe("importPositions", () => {
  it("should import markers from a valid JSON string", () => {
    const jsonString = JSON.stringify({
      exportedAt: "2024-01-01T00:00:00.000Z",
      positions: [
        {
          id: "0",
          color: "#FF0000",
          label: "Test Marker 1",
          coordinatesString: "10,20",
          parserIndex: 2,
          selectedPossibleCoordinates: [{ latLon: [10, 20], meta: {} }],
        },
      ],
    });

    const mockSetAttribute = jest.fn();
    const originalCreateElement = document.createElement;
    document.createElement = jest.fn(() => ({
      setAttribute: mockSetAttribute,
    }));

    const markerManager = new MarkerManager(mockMap);
    markerManager.importPositions(jsonString);

    expect(markerManager.tempMarkers).toHaveLength(1);
    expect(Marker).toHaveBeenCalledTimes(1);

    expect(mockSetAttribute).toHaveBeenCalledWith("color", "#FF0000");
    expect(mockSetAttribute).toHaveBeenCalledWith("label", "Test Marker 1");
    expect(mockSetAttribute).toHaveBeenCalledWith(
      "coordinates-string",
      "10,20",
    );
    expect(mockSetAttribute).toHaveBeenCalledWith("parser-index", 2);

    const markerInstance = Marker.mock.results[0].value;
    expect(markerInstance.setLngLat).toHaveBeenCalledWith({
      lng: 20,
      lat: 10,
    });
    expect(markerInstance.addTo).toHaveBeenCalledWith(mockMap);
    document.createElement = originalCreateElement;
  });

  it("should import multiple markers from a valid JSON string", () => {
    const jsonString = JSON.stringify({
      exportedAt: "2024-01-01T00:00:00.000Z",
      positions: [
        {
          id: "0",
          color: "#FF0000",
          label: "Test Marker 1",
          coordinatesString: "10,20",
          parserIndex: 0,
          selectedPossibleCoordinates: [{ latLon: [10, 20], meta: {} }],
        },
        {
          id: "1",
          color: "#00FF00",
          label: "Test Marker 2",
          coordinatesString: "30,40",
          parserIndex: 1,
          selectedPossibleCoordinates: [{ latLon: [30, 40], meta: {} }],
        },
      ],
    });

    const originalCreateElement = document.createElement;
    const createdElements = [];
    document.createElement = jest.fn((tag) => {
      if (tag === "mapbox-marker") {
        const attributes = {};
        const el = {
          setAttribute: (key, value) => {
            attributes[key] = value;
          },
          getAttribute: (key) => attributes[key],
        };
        createdElements.push(el);
        return el;
      }
      return originalCreateElement(tag);
    });

    const markerManager = new MarkerManager(mockMap);
    markerManager.importPositions(jsonString);

    expect(markerManager.tempMarkers).toHaveLength(2);
    expect(Marker).toHaveBeenCalledTimes(2);

    expect(createdElements[0].getAttribute("parser-index")).toBe(0);
    expect(createdElements[1].getAttribute("parser-index")).toBe(1);

    expect(Marker.mock.results[0].value.setLngLat).toHaveBeenCalledWith({
      lng: 20,
      lat: 10,
    });

    expect(Marker.mock.results[1].value.setLngLat).toHaveBeenCalledWith({
      lng: 40,
      lat: 30,
    });
    document.createElement = originalCreateElement;
  });

  it("should handle an empty positions array gracefully", () => {
    const jsonString = JSON.stringify({
      exportedAt: "2024-01-01T00:00:00.000Z",
      positions: [],
    });

    const markerManager = new MarkerManager(mockMap);
    markerManager.importPositions(jsonString);

    expect(Marker).not.toHaveBeenCalled();
  });

  it("should log an error for invalid JSON string", () => {
    const invalidJsonString = "this is not valid json";
    const consoleErrorSpy = jest
      .spyOn(console, "error")
      .mockImplementation(() => {});

    const markerManager = new MarkerManager(mockMap);
    markerManager.importPositions(invalidJsonString);

    expect(consoleErrorSpy).toHaveBeenCalledTimes(1);
    expect(consoleErrorSpy).toHaveBeenCalledWith(
      "Import failed",
      expect.any(Error),
    );
    consoleErrorSpy.mockRestore();
  });

  it("should load markers from localStorage using loadMarkers", () => {
    const storedJson = JSON.stringify({
      exportedAt: "2024-01-01T00:00:00.000Z",
      positions: [
        {
          id: "0",
          color: "#ABCDEF",
          label: "Loaded Marker",
          coordinatesString: "50,60",
          parserIndex: 3,
          selectedPossibleCoordinates: [{ latLon: [50, 60], meta: {} }],
        },
      ],
    });
    localStorage.setItem("tempMarkers", storedJson);

    const mockSetAttribute = jest.fn();
    const originalCreateElement = document.createElement;
    document.createElement = jest.fn(() => ({
      setAttribute: mockSetAttribute,
    }));

    const markerManager = new MarkerManager(mockMap);
    markerManager.loadMarkers();

    expect(localStorage.getItem).toHaveBeenCalledWith("tempMarkers");
    expect(Marker).toHaveBeenCalledTimes(1);
    expect(mockSetAttribute).toHaveBeenCalledWith("color", "#ABCDEF");
    expect(mockSetAttribute).toHaveBeenCalledWith("label", "Loaded Marker");
    expect(mockSetAttribute).toHaveBeenCalledWith("parser-index", 3);

    expect(Marker.mock.results[0].value.setLngLat).toHaveBeenCalledWith({
      lng: 60,
      lat: 50,
    });
    document.createElement = originalCreateElement;
  });

  it("should do nothing if no markers are in localStorage", () => {
    localStorage.getItem.mockReturnValue(null);

    const markerManager = new MarkerManager(mockMap);
    markerManager.loadMarkers();

    expect(localStorage.getItem).toHaveBeenCalledWith("tempMarkers");
    expect(Marker).not.toHaveBeenCalled();
  });
});
