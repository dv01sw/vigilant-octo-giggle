/** @jest-environment jsdom */

import { offlineStyle, withoutText, isOfflineStyle, OFFLINE_STYLE_NAME } from "../js/offline_map.js";

test("the offline style needs no network resources", () => {
  const style = offlineStyle(false);
  expect(style.name).toBe(OFFLINE_STYLE_NAME);
  expect(style.glyphs).toBeUndefined();
  expect(style.sprite).toBeUndefined();
  expect(Object.values(style.sources).every((source) => source.type === "geojson")).toBe(true);
  expect(isOfflineStyle({ getStyle: () => style })).toBe(true);
  expect(isOfflineStyle({ getStyle: () => ({ name: "Mapbox Dark" }) })).toBe(false);
});

test("withoutText strips text properties from symbol layers only", () => {
  const symbol = {
    id: "s",
    type: "symbol",
    layout: { "icon-image": "x", "text-field": ["get", "name"], "text-size": 10 },
    paint: { "icon-opacity": 1, "text-color": "#000" },
  };
  expect(withoutText(symbol)).toEqual({
    id: "s",
    type: "symbol",
    layout: { "icon-image": "x" },
    paint: { "icon-opacity": 1 },
  });
  const line = { id: "l", type: "line", paint: { "line-color": "#000" } };
  expect(withoutText(line)).toBe(line);
});
