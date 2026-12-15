/** @jest-environment jsdom */

import { casePositionsToFeatures } from "../js/map_layer_manager.js";
import { getLayerStyles } from "../js/map_layer_styles.js";

describe("case map markers", () => {
  it("preserves supplied marker shape and color and suppresses hidden labels", () => {
    const [feature] = casePositionsToFeatures([
      {
        id: "case-1",
        name: "Example-2026",
        positions: [[1, 35, 15]],
        shape: "★",
        color: "#000000",
        show_label: false,
      },
    ]);

    expect(feature.properties).toMatchObject({
      shape: "★",
      color: "#000000",
      show_label: false,
      short_name: null,
      position_type: null,
    });
  });

  it("defaults missing shapes to circles styled like the original case markers", () => {
    const [feature] = casePositionsToFeatures([
      { id: "case-2", positions: [[1, 35, 15]] },
    ]);
    const marker = getLayerStyles(false).caseLayers.find(({ id }) => id === "cases");

    expect(feature.properties.shape).toBe("●");
    expect(marker.type).toBe("symbol");
    expect(marker.layout["text-field"]).toEqual([
      "coalesce",
      ["get", "shape"],
      "●",
    ]);
    expect(marker.layout["text-size"]).toEqual([
      "case",
      ["==", ["get", "is_latest"], true],
      16,
      14,
    ]);
    expect(marker.paint["text-halo-color"]).toBe("#ffffff");
    expect(marker.paint["text-halo-width"]).toBe(2);
    expect(marker.paint["text-halo-blur"]).toBe(0);
    expect(marker.paint["text-emissive-strength"]).toBe(0.95);
    expect(marker.paint["text-color"]).toEqual([
      "case",
      [
        "==",
        ["downcase", ["coalesce", ["get", "position_type"], ""]],
        "orbit",
      ],
      "hsla(51.2, 100%, 50%, 1)",
      [
        "coalesce",
        ["get", "color"],
        ["case", ["==", ["get", "is_latest"], true], "#d900ff", "#a67fad"],
      ],
    ]);

    const darkMarker = getLayerStyles(true).caseLayers.find(({ id }) => id === "cases");
    expect(darkMarker.paint["text-color"]).toEqual([
      "case",
      [
        "==",
        ["downcase", ["coalesce", ["get", "position_type"], ""]],
        "orbit",
      ],
      "hsla(51.2, 100%, 50%, 1)",
      [
        "coalesce",
        ["get", "color"],
        ["case", ["==", ["get", "is_latest"], true], "#e680ff", "#c2a2d9"],
      ],
    ]);
  });

  it("forwards Orbit position types to marker features", () => {
    const [older, latest] = casePositionsToFeatures([
      {
        id: "case-3",
        position_types: { 1: "DC", 2: "Orbit" },
        positions: [
          [1, 35, 15],
          [2, 36, 16],
        ],
      },
    ]).filter(({ geometry }) => geometry.type === "Point");

    expect(older.properties).toMatchObject({
      position_type: "DC",
      is_latest: false,
    });
    expect(latest.properties).toMatchObject({
      position_type: "Orbit",
      is_latest: true,
    });
  });
});
