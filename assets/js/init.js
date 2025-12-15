// Initialize theme and column state before page render
// This script runs synchronously (not deferred) to prevent flash of unstyled content
(() => {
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
})();

// Initialize column state before page render
// This is not in app.js because that script is being deferred
if (localStorage.rightColumnCollapsed === "true") {
  document.addEventListener("DOMContentLoaded", function () {
    const leftColumn = document.getElementById("left-column");
    const rightColumn = document.getElementById("right-column");
    const toggleButton = document.getElementById("column-toggle");
    const toggleIcon =
      toggleButton && toggleButton.querySelector(".toggle-icon");
    const countElement =
      toggleButton && toggleButton.querySelector(".event-count");
    const closeText = toggleButton && toggleButton.querySelector(".close-text");
    const leftColumnContent =
      leftColumn && leftColumn.querySelector(".left-column-content");

    if (leftColumn && rightColumn && toggleButton && toggleIcon) {
      leftColumn.classList.remove("w-1/2");
      leftColumn.classList.add("w-full");
      rightColumn.classList.add("hidden");
      toggleIcon.classList.add("rotate-180", "hidden");
      closeText.classList.add("hidden");

      // Set and show the event count
      if (countElement) {
        const eventElements = document.querySelectorAll("#assoc_events > div");
        countElement.textContent = `${eventElements.length} log entries`;
        countElement.classList.remove("hidden");
      }

      leftColumnContent?.classList.add("md:columns-2", "gap-8");
    }
  });
}
