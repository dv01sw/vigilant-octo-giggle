// Offline support for the live map: browser track storage, the service worker,
// the data freshness indicator and mounting the map from a cached page.
import { PositionStore, STATUS_EVENT } from "./position_store.js";

export const STALE_AFTER_MS = 10 * 60 * 1000;
export const EXPIRED_AFTER_MS = 2 * 60 * 60 * 1000;

const LEVEL_CLASSES = {
  green: "bg-success shadow-[0_0_6px_1px_var(--color-success)]",
  yellow: "bg-warning shadow-[0_0_6px_1px_var(--color-warning)]",
  red: "bg-error shadow-[0_0_6px_1px_var(--color-error)]",
};
const DOT_CLASS = "inline-block size-2 rounded-full transition-colors duration-500";

// green: connected and data received in the last 10 minutes.
// yellow: data older than 10 minutes, or no connection.
// red: data older than two hours, or none at all.
export function dataFreshness(status, now = Date.now()) {
  const times = [status.lastSync, status.lastIncrementalAt]
    .filter(Boolean)
    .map((time) => Date.parse(time))
    .filter(Number.isFinite);
  if (times.length === 0) return { level: "red", age: null };

  const age = Math.max(0, now - Math.max(...times));
  const level =
    age > EXPIRED_AFTER_MS
      ? "red"
      : age > STALE_AFTER_MS || !status.connected
        ? "yellow"
        : "green";
  return { level, age };
}

export function formatAge(age) {
  if (age === null) return "no data";
  const minutes = Math.floor(age / 60000);
  if (minutes < 1) return "live";
  if (minutes < 60) return `${minutes} min`;
  const hours = Math.floor(minutes / 60);
  if (hours < 48) return `${hours} h`;
  return `${Math.floor(hours / 24)} d`;
}

const formatTime = (time) => (time ? new Date(time).toLocaleString() : "never");

export function renderSyncIndicator(element, status, now = Date.now()) {
  if (!element) return;
  const { level, age } = dataFreshness(status, now);
  const dot = element.querySelector("[data-sync-dot]");
  const label = element.querySelector("[data-sync-label]");
  element.dataset.level = level;
  if (dot) dot.className = `${DOT_CLASS} ${LEVEL_CLASSES[level]}`;
  if (label) label.textContent = formatAge(age);
  element.title = [
    `PSN data: ${formatAge(age)}`,
    `Connection: ${status.connected ? "online" : "offline"}`,
    `Local data: ${status.state}${status.error ? ` (${status.error})` : ""}`,
    `${status.tracks} tracks, ${status.positions} positions`,
    `Last full sync: ${formatTime(status.lastSync)}`,
    `Last position: ${formatTime(status.lastIncrementalAt)}`,
  ].join("\n");
}

export function liveMapElement(root = document) {
  return [...root.querySelectorAll('[phx-hook="Mapbox"]')].find((el) => {
    try {
      return JSON.parse(el.dataset.mapTools || "[]").includes("live_tracks");
    } catch {
      return false;
    }
  });
}

const currentUserId = () => document.documentElement.dataset.userId;

export function initOfflineMap() {
  const userId = currentUserId();
  let lastStatus = null;
  const render = () =>
    lastStatus && renderSyncIndicator(document.getElementById("map-sync-status"), lastStatus);

  window.addEventListener(STATUS_EVENT, ({ detail }) => {
    lastStatus = detail;
    render();
  });
  // Ages change while nothing arrives, so the indicator is redrawn regularly.
  setInterval(render, 30000);

  if (userId) {
    try {
      window.positionStore = new PositionStore(userId);
      window.positionStore.initialTracksPromise = window.positionStore.loadTracks();
      window.positionStore.initialTracksPromise.catch(console.warn);
    } catch (error) {
      console.warn("Local position storage unavailable", error);
      window.dispatchEvent(
        new CustomEvent(STATUS_EVENT, {
          detail: {
            state: "error",
            error: error.message || String(error),
            connected: false,
            tracks: 0,
            positions: 0,
            lastSync: null,
            lastIncrementalAt: null,
          },
        }),
      );
    }
  } else {
    // Logged out: remove every user's cached tracks and the cached map page.
    PositionStore.clearAll().catch(console.warn);
    navigator.serviceWorker?.controller?.postMessage({ type: "clear-map-cache" });
  }

  if (userId && "serviceWorker" in navigator) {
    navigator.serviceWorker
      .register("/service-worker.js")
      .then(() => navigator.serviceWorker.ready)
      .then((registration) => {
        if (!liveMapElement()) return;
        const assets = [...document.querySelectorAll("script[src], link[rel=stylesheet]")]
          .map((element) => element.src || element.href)
          .filter((url) => new URL(url).origin === location.origin);
        registration.active?.postMessage({ type: "prime-map-cache", assets });
      })
      .catch(console.warn);
  }
}

// A cached live map page can load before its socket can join. Mount the map
// on its own, then let the real hook take over once the connection returns.
export function bootstrapOfflineMap(Mapbox, delay = 1500) {
  if (!currentUserId()) return;
  setTimeout(() => {
    const el = liveMapElement();
    if (!el || window.mapHookMounted || window.offlineMapHook) return;
    const hook = {
      ...Mapbox,
      el,
      isOfflineBootstrap: true,
      handleEvent() {},
      pushEvent() {
        return Promise.resolve();
      },
    };
    window.offlineMapHook = hook;
    hook.mounted();
    window.positionStore?.setConnected(false);
  }, delay);
}
