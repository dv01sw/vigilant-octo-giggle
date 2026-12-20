/** @jest-environment jsdom */

import {
  dataFreshness,
  formatAge,
  renderSyncIndicator,
  liveMapElement,
} from "../js/offline_sync.js";

const now = Date.parse("2026-12-20T12:00:00Z");
const minutesAgo = (minutes) => new Date(now - minutes * 60000).toISOString();

test("freshness is green only when online with recent data", () => {
  expect(dataFreshness({ connected: true, lastSync: minutesAgo(2) }, now).level).toBe("green");
  expect(dataFreshness({ connected: false, lastSync: minutesAgo(2) }, now).level).toBe("yellow");
  expect(
    dataFreshness({ connected: true, lastSync: minutesAgo(30), lastIncrementalAt: minutesAgo(1) }, now)
      .level,
  ).toBe("green");
  expect(dataFreshness({ connected: true, lastSync: minutesAgo(11) }, now).level).toBe("yellow");
  expect(dataFreshness({ connected: true, lastSync: minutesAgo(121) }, now).level).toBe("red");
  expect(dataFreshness({ connected: true }, now)).toEqual({ level: "red", age: null });
});

test("formats data age briefly", () => {
  expect(formatAge(null)).toBe("no data");
  expect(formatAge(20000)).toBe("live");
  expect(formatAge(12 * 60000)).toBe("12 min");
  expect(formatAge(3 * 3600000)).toBe("3 h");
  expect(formatAge(72 * 3600000)).toBe("3 d");
});

test("renders the indicator dot, label and details", () => {
  document.body.innerHTML = `
    <div id="map-sync-status"><span data-sync-dot></span><span data-sync-label></span></div>`;
  const element = document.getElementById("map-sync-status");
  renderSyncIndicator(
    element,
    {
      state: "up to date",
      connected: true,
      tracks: 3,
      positions: 9,
      lastSync: minutesAgo(15),
      lastIncrementalAt: null,
    },
    now,
  );
  expect(element.dataset.level).toBe("yellow");
  expect(element.querySelector("[data-sync-dot]").className).toContain("bg-warning");
  expect(element.querySelector("[data-sync-label]").textContent).toBe("15 min");
  expect(element.title).toContain("PSN data: 15 min");
  expect(element.title).toContain("3 tracks, 9 positions");
});

test("finds only the map element with live tracks", () => {
  document.body.innerHTML = `
    <div id="embedded" phx-hook="Mapbox" data-map-tools='["case_layers"]'></div>
    <div id="case-map" phx-hook="Mapbox" data-map-tools='["case_layers","live_tracks"]'></div>`;
  expect(liveMapElement().id).toBe("case-map");
});
