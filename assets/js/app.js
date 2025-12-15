// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html";

// Report uncaught exceptions
import { appsignal } from "./appsignal";
import { plugin } from "@appsignal/plugin-window-events";
appsignal.use(plugin());

import { eventBus } from "./event_bus.js";
window.eventBus = eventBus;

// Establish Phoenix Socket and LiveView configuration.
import { Socket } from "phoenix";
import { LiveSocket } from "phoenix_live_view";
import topbar from "../vendor/topbar";
import { Mapbox, LayerToggle } from "./map_hooks";

// Formatting buttons
import "@github/markdown-toolbar-element";

window.addEventListener("phx:live_reload:attached", ({ detail: reloader }) => {
  // Enable server log streaming to client.
  // Disable with reloader.disableServerLogs()
  reloader.enableServerLogs();
  window.liveReloader = reloader;
});

let Hooks = {};

Hooks.Mapbox = Mapbox;
Hooks.LayerToggle = LayerToggle;

Hooks.FadeIn = {
  updated() {
    this.el.classList.add("fade-in");
  },
  mounted() {
    if (document.body.classList.contains("initial-mount-complete")) {
      this.el.classList.add("fade-in");
    }
  },
};

Hooks.ParentMount = {
  mounted() {
    // Enable insert animation 100ms after page load
    setTimeout(function () {
      document.body.classList.add("initial-mount-complete");
    }, 100);
  },
};

Hooks.FormHelpers = {
  updated() {
    // `this.el` references the parent form
    let firstError = this.el.querySelector(".has-errors");
    if (firstError) {
      firstError.scrollIntoView({
        behavior: "smooth",
        block: "end",
        inline: "nearest",
      });
    }
  },
};
Hooks.ThemeToggle = {
  mounted() {
    this.updateTheme(localStorage.theme || "system");
    this.handleClickOutside = (event) => {
      if (!this.el.contains(event.target)) {
        this.hideThemeMenu();
      }
    };
    document.addEventListener("click", this.handleClickOutside);

    this.el.querySelectorAll("#theme-menu a").forEach((link) => {
      link.addEventListener("click", (event) => {
        event.preventDefault();
        const theme = event.target.getAttribute("phx-value-theme");
        this.setTheme(theme);
      });
    });
  },
  destroyed() {
    document.removeEventListener("click", this.handleClickOutside);
  },
  updated() {
    this.updateTheme(localStorage.theme || "system");
  },
  updateTheme(theme) {
    const isDark =
      theme === "dark" ||
      (theme === "system" &&
        window.matchMedia("(prefers-color-scheme: dark)").matches);

    if (isDark) {
      document.documentElement.classList.add("dark");
    } else {
      document.documentElement.classList.remove("dark");
    }
    this.updateIcons(theme);
    window.dispatchEvent(
      new CustomEvent("theme-changed", { detail: { isDark } }),
    );
  },
  updateIcons(theme) {
    const lightIcon = this.el.querySelector(".light-icon");
    const darkIcon = this.el.querySelector(".dark-icon");
    const systemIcon = this.el.querySelector(".system-icon");
    if (theme === "dark") {
      lightIcon.style.display = "none";
      darkIcon.style.display = "block";
      systemIcon.style.display = "none";
    } else if (theme === "light") {
      lightIcon.style.display = "block";
      darkIcon.style.display = "none";
      systemIcon.style.display = "none";
    } else {
      lightIcon.style.display = "none";
      darkIcon.style.display = "none";
      systemIcon.style.display = "block";
    }
  },
  hideThemeMenu() {
    this.el.querySelector("#theme-menu").style.display = "none";
  },
  toggleThemeMenu() {
    const menu = this.el.querySelector("#theme-menu");
    menu.style.display = menu.style.display === "none" ? "block" : "none";
  },
  setTheme(theme) {
    localStorage.theme = theme;
    this.updateTheme(theme);
    this.hideThemeMenu();
  },
};

Hooks.ColumnToggle = {
  mounted() {
    // Initialize column state from localStorage
    const isCollapsed = localStorage.getItem("rightColumnCollapsed") === "true";
    this.updateColumnState(isCollapsed);

    this.el.addEventListener("click", () => {
      const isCurrentlyCollapsed =
        localStorage.getItem("rightColumnCollapsed") === "true";
      this.updateColumnState(!isCurrentlyCollapsed);
    });

    // Set initial event count
    this.updateEventCount();
  },

  updateEventCount() {
    const eventElements = document.querySelectorAll("#assoc_events > div");
    const countElement = this.el.querySelector(".event-count");
    if (countElement) {
      countElement.textContent = `${eventElements.length} messages`;
    }
  },

  updateColumnState(collapsed) {
    const leftColumn = document.getElementById("left-column");
    const rightColumn = document.getElementById("right-column");
    const toggleIcon = this.el.querySelector(".toggle-icon");
    const toggleButton = this.el;
    const leftColumnContent = leftColumn.querySelector(".left-column-content");
    const countElement = toggleButton.querySelector(".event-count");
    const closeText = toggleButton.querySelector(".close-text");

    localStorage.setItem("rightColumnCollapsed", collapsed);

    if (collapsed) {
      leftColumn.classList.remove("w-1/2");
      leftColumn.classList.add("w-full");
      rightColumn.classList.add("hidden");
      toggleIcon.classList.add("rotate-180", "hidden");
      closeText.classList.add("hidden");
      countElement.classList.remove("hidden");
      toggleButton.classList.remove("right-4");
      toggleButton.classList.add("right-0", "rounded-l-full", "rounded-r-none");
      leftColumnContent?.classList.add("md:columns-2", "gap-8");
    } else {
      leftColumn.classList.remove("w-full");
      leftColumn.classList.add("w-1/2");
      rightColumn.classList.remove("hidden");
      toggleIcon.classList.remove("rotate-180", "hidden");
      closeText.classList.remove("hidden");
      countElement.classList.add("hidden");
      toggleButton.classList.add("right-4");
      toggleButton.classList.remove(
        "right-0",
        "rounded-l-full",
        "rounded-r-none",
      );
      leftColumnContent?.classList.remove("md:columns-2", "gap-8");
    }
  },
};

let csrfToken = document
  .querySelector("meta[name='csrf-token']")
  .getAttribute("content");
let liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: { _csrf_token: csrfToken },
  hooks: Hooks,
  dom: {
    onBeforeElUpdated: (fromEl, toEl) => {
      if (["DIALOG", "DETAILS", "TEXTAREA"].indexOf(fromEl.tagName) >= 0) {
        Array.from(fromEl.attributes).forEach((attr) => {
          toEl.setAttribute(attr.name, attr.value);
        });
      }
    },
  },
  metadata: {
    keydown: (event, _element) => {
      return {
        ctrlKey: event.ctrlKey,
      };
    },
  },
});

// Show progress bar on live navigation and form submits
topbar.config({
  barColors: { 0: "#ffc700" },
  shadowColor: "rgba(0, 0, 0, .3)",
});
window.addEventListener("phx:page-loading-start", (_info) => topbar.show(300));
window.addEventListener("phx:page-loading-stop", (_info) => topbar.hide());

// Enable server log streaming to client.
window.addEventListener("phx:live_reload:attached", ({ detail: reloader }) => {
  reloader.enableServerLogs();
  window.liveReloader = reloader;
});

// connect if there are any LiveViews on the page
liveSocket.connect();

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket;
