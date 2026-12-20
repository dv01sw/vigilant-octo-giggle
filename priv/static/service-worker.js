// Keeps the live map page and its assets available offline.
// Track data is stored separately in IndexedDB by assets/js/position_store.js.
const CACHE_PREFIX = "ccm-map-";
const CACHE_NAME = `${CACHE_PREFIX}v1`;
const SHELL_KEY = "/__offline_live_map_shell__";
const SHELL_PATH = "/live-map";
const CORE_ASSETS = [
  "/assets/js/app.js",
  "/assets/js/init.js",
  "/assets/main.css",
  "/site.webmanifest",
];

const mapPath = (path) => path === SHELL_PATH || path.startsWith(`${SHELL_PATH}/`);
// The live map element carries the live_tracks tool; other pages never cache as the shell.
const isLiveMapPage = (html) => html.includes("phx-hook=\"Mapbox\"") && html.includes("live_tracks");

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then(async (cache) => {
      await Promise.allSettled(CORE_ASSETS.map((url) => cache.add(url)));
      await self.skipWaiting();
    }),
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    Promise.all([
      caches.keys().then((keys) =>
        Promise.all(
          keys
            .filter((key) => key.startsWith(CACHE_PREFIX) && key !== CACHE_NAME)
            .map((key) => caches.delete(key)),
        ),
      ),
      self.clients.claim(),
    ]),
  );
});

self.addEventListener("message", (event) => {
  if (event.data?.type === "clear-map-cache") {
    event.waitUntil(caches.delete(CACHE_NAME));
  } else if (event.data?.type === "prime-map-cache") {
    event.waitUntil(
      (async () => {
        const cache = await caches.open(CACHE_NAME);
        const response = await fetch(SHELL_PATH, { credentials: "include", cache: "no-store" });
        if (response.ok && !response.redirected && isLiveMapPage(await response.clone().text())) {
          await cache.put(SHELL_KEY, response);
        }
        await Promise.allSettled((event.data.assets || []).map((url) => cache.add(url)));
      })().catch(() => {}),
    );
  }
});

self.addEventListener("fetch", (event) => {
  const request = event.request;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;

  // Logging out (a DELETE sent as a form POST) drops the cached page.
  if (url.pathname === "/users/log-out" && request.method !== "GET") {
    event.respondWith(
      fetch(request).then(async (response) => {
        if (response.ok || response.redirected || response.type === "opaqueredirect") {
          await caches.delete(CACHE_NAME);
        }
        return response;
      }),
    );
    return;
  }

  if (request.method !== "GET") return;

  if (request.mode === "navigate" && mapPath(url.pathname)) {
    event.respondWith(
      (async () => {
        const cache = await caches.open(CACHE_NAME);
        const controller = new AbortController();
        const timeout = setTimeout(() => controller.abort(), 4000);
        try {
          const response = await fetch(request, { signal: controller.signal });
          if (
            response.ok &&
            !response.redirected &&
            isLiveMapPage(await response.clone().text())
          ) {
            await cache.put(SHELL_KEY, response.clone());
          }
          return response;
        } catch (error) {
          const shell = await cache.match(SHELL_KEY);
          if (shell) return shell;
          throw error;
        } finally {
          clearTimeout(timeout);
        }
      })(),
    );
    return;
  }

  const staticAsset =
    url.pathname.startsWith("/assets/") ||
    url.pathname.startsWith("/images/") ||
    CORE_ASSETS.includes(url.pathname) ||
    url.pathname.startsWith("/web-app-manifest-") ||
    url.pathname.startsWith("/favicon");
  if (staticAsset) {
    event.respondWith(
      (async () => {
        const cache = await caches.open(CACHE_NAME);
        try {
          const response = await fetch(request);
          if (response.ok) await cache.put(request, response.clone());
          return response;
        } catch (error) {
          const cached = await cache.match(request);
          if (cached) return cached;
          throw error;
        }
      })(),
    );
  }
});
