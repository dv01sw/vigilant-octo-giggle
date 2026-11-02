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

// Apply the persisted state before the body is parsed, avoiding a pane flash.
ColumnToggleHelper.initializeFromStorage();

document.addEventListener("DOMContentLoaded", function () {
  // Pre-mount date grouping to prevent flash of ungrouped items
  document.querySelectorAll('[phx-hook="DateGrouper"]').forEach(groupItems);
});
