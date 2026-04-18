// Initialize theme and column state before page render
// This script runs synchronously (not deferred) to prevent flash of unstyled content
(() => {
  // Mark as JS-enabled
  document.documentElement.classList.add("js");

  const setTheme = (theme) => {
    if (theme === "system") {
      localStorage.removeItem("phx:theme");
      document.documentElement.removeAttribute("data-theme");
    } else {
      localStorage.setItem("phx:theme", theme);
      document.documentElement.setAttribute("data-theme", theme);
    }
  };
  if (!document.documentElement.hasAttribute("data-theme")) {
    setTheme(localStorage.getItem("phx:theme") || "system");
  }
  window.addEventListener(
    "storage",
    (e) => e.key === "phx:theme" && setTheme(e.newValue || "system"),
  );
  window.addEventListener("phx:set-theme", (e) =>
    setTheme(e.target.dataset.phxTheme),
  );

  window.isWallaby = navigator.userAgent.includes("Wallaby");
})();

import { ColumnToggleHelper } from "./column_toggle.js";
import { groupItems } from "./date_grouping.js";

// Initialize column state before page render
// This is not in app.js because that script is being deferred
document.addEventListener("DOMContentLoaded", function () {
  if (localStorage.rightColumnCollapsed === "true") {
    ColumnToggleHelper.updateColumnState(true);
  }

  // Pre-mount date grouping to prevent flash of ungrouped items
  document.querySelectorAll('[phx-hook="DateGrouper"]').forEach(groupItems);
});
