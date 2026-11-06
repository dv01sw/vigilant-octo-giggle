export function installMapExtensions(map, extensions, isDark, data = {}) {
  extensions.forEach((extension) => {
    map.addSource(extension.source, {
      type: "geojson",
      data: data[extension.id] || { type: "FeatureCollection", features: [] },
    });

    const layers = isDark ? extension.layers_dark : extension.layers_light;
    layers.forEach((layer) => map.addLayer(layer));
  });
}
