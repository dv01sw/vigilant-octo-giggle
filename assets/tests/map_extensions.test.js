import { installMapExtensions } from "../js/map_extensions.js";

describe("installMapExtensions", () => {
  const extension = {
    id: "example",
    source: "example-source",
    layers_light: [{ id: "light-layer", source: "example-source" }],
    layers_dark: [{ id: "dark-layer", source: "example-source" }],
  };

  it("restores plugin GeoJSON after a style change", () => {
    const map = { addSource: jest.fn(), addLayer: jest.fn() };
    const geojson = { type: "FeatureCollection", features: [{ type: "Feature" }] };

    installMapExtensions(map, [extension], false, { example: geojson });
    expect(map.addSource).toHaveBeenCalledWith("example-source", {
      type: "geojson",
      data: geojson,
    });
    expect(map.addLayer).toHaveBeenCalledWith(extension.layers_light[0]);

    map.addSource.mockClear();
    map.addLayer.mockClear();
    installMapExtensions(map, [extension], true, { example: geojson });
    expect(map.addSource).toHaveBeenCalledWith("example-source", {
      type: "geojson",
      data: geojson,
    });
    expect(map.addLayer).toHaveBeenCalledWith(extension.layers_dark[0]);
  });
});
