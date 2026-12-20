// Map style and helpers used while the live map has no network connection.
import land from "../map_data/ne_110m_land.json";
import { settingsProvider } from "./settings_provider.js";

export const OFFLINE_STYLE_NAME = "Offline map";
const SHIP_LABEL_PREFIX = "ngo-ship-label:";

// A self-contained style: Natural Earth land polygons on a plain sea, no tiles,
// sprites or glyphs that would need the network.
export const offlineStyle = (isDark) => ({
  version: 8,
  name: OFFLINE_STYLE_NAME,
  sources: { land: { type: "geojson", data: land } },
  layers: [
    {
      id: "offline-sea",
      type: "background",
      paint: { "background-color": isDark ? "#071018" : "#10232d" },
    },
    {
      id: "offline-land",
      type: "fill",
      source: "land",
      paint: { "fill-color": isDark ? "#3d4b43" : "#e4e6d3" },
    },
    {
      id: "offline-coast",
      type: "line",
      source: "land",
      paint: { "line-color": isDark ? "#7a8c83" : "#aab8a4", "line-width": 1 },
    },
  ],
});

export const isOfflineStyle = (map) => map?.getStyle()?.name === OFFLINE_STYLE_NAME;

// The offline style has no glyph source. A symbol layer with a text field would
// fail to render its icon as well, so text properties are removed.
export function withoutText(layer) {
  if (layer?.type !== "symbol" || !layer.layout?.["text-field"]) return layer;
  const strip = (props = {}) =>
    Object.fromEntries(Object.entries(props).filter(([key]) => !key.startsWith("text-")));
  return { ...layer, layout: strip(layer.layout), paint: strip(layer.paint) };
}

// NGO ship names are drawn as images, because text needs glyphs.
export function offlineShipLabelLayer() {
  const visible = settingsProvider.get().visibility.ships.ngo.point;
  return {
    id: "ships.ngo.label",
    type: "symbol",
    source: "positions",
    filter: [
      "all",
      ["==", ["get", "type"], "ship"],
      ["==", ["get", "favourite"], true],
    ],
    layout: {
      "icon-image": ["concat", SHIP_LABEL_PREFIX, ["get", "displayName"]],
      "icon-anchor": "left",
      "icon-offset": [10, 0],
      "icon-rotation-alignment": "viewport",
      "icon-allow-overlap": false,
      visibility: visible ? "visible" : "none",
    },
  };
}

export function addOfflineShipLabelImage(map, id) {
  if (!id?.startsWith(SHIP_LABEL_PREFIX) || map.hasImage(id)) return;

  const name = id.slice(SHIP_LABEL_PREFIX.length);
  const canvas = document.createElement("canvas");
  const context = canvas.getContext("2d");
  const font = "600 12px sans-serif";
  context.font = font;
  const width = Math.ceil(context.measureText(name).width) + 6;
  canvas.width = width * 2;
  canvas.height = 40;
  context.scale(2, 2);
  context.font = font;
  context.textBaseline = "middle";
  context.lineJoin = "round";
  context.lineWidth = 3;
  context.strokeStyle = "#111827";
  context.fillStyle = "#ffe650";
  context.strokeText(name, 3, 10);
  context.fillText(name, 3, 10);
  map.addImage(id, context.getImageData(0, 0, canvas.width, canvas.height), {
    pixelRatio: 2,
  });
}
