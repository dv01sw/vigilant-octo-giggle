/** @jest-environment jsdom */

import {
  addCaseRouteDensityLayers,
  addDepartureCountLayers,
  caseRouteDensityToFeatures,
  departureCountsToFeatures,
} from "../js/map_layer_manager.js";
import { getStatisticsLayerStyles } from "../js/map_layer_styles.js";

describe("statistics map GeoJSON", () => {
  it("converts departure counts to proportionally sized point features", () => {
    const features = departureCountsToFeatures([
      {
        place_id: "zuwara",
        name: "Zuwara",
        country: "Libya",
        latitude: 32.934,
        longitude: 12.079,
        departure_count: 4,
      },
      {
        place_id: "sfax",
        name: "Sfax",
        country: "Tunisia",
        latitude: 34.74,
        longitude: 10.76,
        departure_count: 1,
      },
      { latitude: null, longitude: 12, departure_count: 10 },
    ]);

    expect(features).toHaveLength(2);
    expect(features[0]).toMatchObject({
      geometry: { type: "Point", coordinates: [12.079, 32.934] },
      properties: {
        place_id: "zuwara",
        departure_count: 4,
        relative_size: 1,
      },
    });
    expect(features[1].properties.relative_size).toBe(0.5);
  });

  it("converts route-density cells to weighted point features", () => {
    const features = caseRouteDensityToFeatures([
      { latitude: 35, longitude: 12, case_count: 2 },
      { latitude: 35.1, longitude: 12.1, case_count: 8 },
      { latitude: 35.2, longitude: Number.NaN, case_count: 5 },
    ]);

    expect(features).toHaveLength(2);
    expect(features[0]).toMatchObject({
      geometry: { type: "Point", coordinates: [12, 35] },
      properties: { case_count: 2, density_weight: 0.25 },
    });
    expect(features[1].properties.density_weight).toBe(1);
  });

  it("registers independent sources and layers for both datasets", () => {
    const map = {
      addSource: jest.fn(),
      addLayer: jest.fn(),
    };

    addCaseRouteDensityLayers(
      map,
      [{ latitude: 35, longitude: 12, case_count: 3 }],
      false,
    );
    addDepartureCountLayers(
      map,
      [
        {
          place_id: "zuwara",
          latitude: 32.934,
          longitude: 12.079,
          departure_count: 5,
        },
      ],
      false,
    );

    expect(map.addSource.mock.calls.map(([id]) => id)).toEqual([
      "case-route-density",
      "departure-counts",
    ]);
    expect(map.addLayer.mock.calls.map(([layer]) => layer.id)).toEqual([
      "case-route-density-heatmap",
      "departure-count-circles",
      "departure-count-labels",
    ]);
  });

  it("uses a sequential orange palette for route density", () => {
    const { caseRouteDensityLayer } = getStatisticsLayerStyles(false);

    expect(caseRouteDensityLayer.paint["heatmap-color"]).toEqual([
      "interpolate",
      ["linear"],
      ["heatmap-density"],
      0,
      "rgba(255, 237, 213, 0)",
      0.2,
      "rgba(254, 215, 170, 0.55)",
      0.45,
      "rgba(251, 146, 60, 0.72)",
      0.7,
      "rgba(234, 88, 12, 0.82)",
      1,
      "rgba(154, 52, 18, 0.92)",
    ]);
  });
});
