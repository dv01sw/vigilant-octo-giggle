/** @jest-environment jsdom */

import { addMarkerImages, markerImages } from "../js/map_marker_images.js";
import { getLayerStyles } from "../js/map_layer_styles.js";

test("every static map icon is registered for each style load", () => {
  const imageIds = Object.keys(markerImages(false));
  const layers = getLayerStyles(false);
  const staticIcons = [...layers.backgroundLayers, ...layers.vesselLayers]
    .map((layer) => layer.layout?.["icon-image"])
    .filter((id) => typeof id === "string");
  expect(imageIds).toEqual(expect.arrayContaining(staticIcons));

  const originalPath2D = globalThis.Path2D;
  globalThis.Path2D = jest.fn((path) => ({ path }));
  const drawn = [];
  const createElement = jest.spyOn(document, "createElement").mockImplementation(() => {
    const context = {
      scale: jest.fn(),
      transform: jest.fn(),
      fill(path) { drawn.push({ path: path.path, color: this.fillStyle }); },
      getImageData: jest.fn(() => ({ width: 48, height: 48 })),
    };
    return { width: 0, height: 0, getContext: () => context };
  });
  const registered = new Set();
  const map = {
    hasImage: (id) => registered.has(id),
    addImage: jest.fn((id) => registered.add(id)),
  };

  try {
    addMarkerImages(map, false);
    expect([...registered]).toEqual(imageIds);
    expect(map.addImage).toHaveBeenCalledTimes(imageIds.length);
    expect(map.addImage).toHaveBeenCalledWith(
      "tower-fire", { width: 48, height: 48 }, { pixelRatio: 2 },
    );
    expect(drawn.map(({ color }) => color)).toEqual(
      imageIds.map((id) => markerImages(false)[id].color),
    );
    expect(drawn.map(({ path }) => path)).toEqual(
      imageIds.map((id) => markerImages(false)[id].path),
    );

    addMarkerImages(map, false);
    expect(map.addImage).toHaveBeenCalledTimes(imageIds.length);
    registered.clear(); // A new style has its own image registry.
    addMarkerImages(map, true);
    expect(map.addImage).toHaveBeenCalledTimes(imageIds.length * 2);
    expect(drawn.at(-2).color).toBe("#473af8");
    expect(drawn.at(-1).color).toBe("#a0a0a0");
  } finally {
    createElement.mockRestore();
    globalThis.Path2D = originalPath2D;
  }
});
