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

// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html";

// Report uncaught exceptions
import { appsignal } from "./appsignal";
import { plugin } from "@appsignal/plugin-window-events";
appsignal.use(plugin());

import { ColumnToggleHelper } from "./column_toggle.js";

// Establish Phoenix Socket and LiveView configuration.
import { Socket } from "phoenix";
import { LiveSocket } from "phoenix_live_view";
import { hooks as colocatedHooks } from "phoenix-colocated/case_manager";
import topbar from "../vendor/topbar";
import { Mapbox } from "./map_hooks";
import { WindowTool } from "./window_tool";
import { toolStateManager } from "./tool_state_manager.js";
import { groupItems } from "./date_grouping.js";
import { observeMonthPolyfills } from "./month_polyfill.js";
import { pluginHooks } from "ccm-plugin-hooks";
import Uploaders from "./uploaders.js";
import { AttachmentLightbox } from "./attachment_lightbox.js";
import { initOfflineMap, bootstrapOfflineMap } from "./offline_sync.js";

// Formatting buttons
import "@github/markdown-toolbar-element";

let Hooks = { ...colocatedHooks, ...pluginHooks };

Hooks.InsertEventFragment = {
  mounted() {
    this.onClick = (event) => {
      const button = event.target.closest("button[data-fragment]");
      if (!button || !this.el.contains(button)) return;

      const textarea = document.getElementById(button.dataset.target);
      if (!textarea) return;

      const start = textarea.selectionStart;
      const end = textarea.selectionEnd;
      const fragment = button.dataset.fragment;
      const before = textarea.value.slice(0, start);
      const after = textarea.value.slice(end);
      const prefix = before && !/\s$/.test(before) ? " " : "";
      const suffix = after && !/^\s/.test(after) ? " " : "";
      const insertion = `${prefix}${fragment}${suffix}`;

      textarea.setRangeText(insertion, start, end, "end");
      textarea.focus();
      textarea.dispatchEvent(new Event("input", { bubbles: true }));
    };
    this.el.addEventListener("click", this.onClick);
  },
  destroyed() {
    this.el.removeEventListener("click", this.onClick);
  },
};

Hooks.Mapbox = Mapbox;
Hooks.WindowTool = WindowTool;
Hooks.AttachmentLightbox = AttachmentLightbox;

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

Hooks.DateGrouper = {
  mounted() {
    groupItems(this.el);
  },
  updated() {
    groupItems(this.el);
  },
};

Hooks.PreventEnterSubmit = {
  mounted() {
    this.onKeydown = (event) => {
      if (event.key === "Enter") event.preventDefault();
    };
    this.el.addEventListener("keydown", this.onKeydown);
  },
  destroyed() {
    this.el.removeEventListener("keydown", this.onKeydown);
  },
};

Hooks.ToolCloseButton = {
  mounted() {
    this.onClick = (event) => {
      event.preventDefault();
      toolStateManager.setActiveTool(
        null,
        {},
        "user",
        this.pushEvent.bind(this),
      );
    };
    this.el.addEventListener("click", this.onClick);
  },
  destroyed() {
    this.el.removeEventListener("click", this.onClick);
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

Hooks.ColumnToggle = {
  mounted() {
    ColumnToggleHelper.syncButton();
    this.onClick = () => ColumnToggleHelper.updateColumnState(!ColumnToggleHelper.isCollapsed());
    this.onViewportChange = () => ColumnToggleHelper.syncButton();
    this.el.addEventListener("click", this.onClick);
    this.mediaQuery = window.matchMedia("(max-width: 767px)");
    this.mediaQuery.addEventListener("change", this.onViewportChange);
  },
  updated() {
    ColumnToggleHelper.syncButton();
  },
  destroyed() {
    this.el.removeEventListener("click", this.onClick);
    this.mediaQuery?.removeEventListener("change", this.onViewportChange);
  },
};

Hooks.Flash = {
  mounted() {
    this.autoHideTimeout = null;
    this.hideTimeout = null;
    this.animateIn();
    this.setupAutoHide();
  },

  updated() {
    this.animateIn();
    this.setupAutoHide();
  },

  destroyed() {
    this.clearAutoHide();
    // Add exit animation when element is removed
    this.el.classList.add("translate-x-full", "opacity-0");
  },

  animateIn() {
    // Add initial hidden state for animation
    this.el.classList.add("translate-x-full", "opacity-0");
    // Trigger animation after a brief delay
    setTimeout(() => {
      this.el.classList.remove("translate-x-full", "opacity-0");
    }, 10);
  },

  setupAutoHide() {
    this.clearAutoHide();

    // Auto-hide info flashes after 5 seconds
    if (this.el.dataset.kind === "info") {
      this.el.style.display = "";
      this.el.style.opacity = "";
      this.el.style.transition = "";

      this.autoHideTimeout = setTimeout(() => {
        this.autoHideTimeout = null;
        this.el.style.transition = "opacity 0.3s ease-out";
        this.el.style.opacity = "0";
        this.hideTimeout = setTimeout(() => {
          this.hideTimeout = null;
          this.el.style.display = "none";
        }, 300);
      }, 5000);
    }
  },

  clearAutoHide() {
    if (this.autoHideTimeout) {
      clearTimeout(this.autoHideTimeout);
      this.autoHideTimeout = null;
    }

    if (this.hideTimeout) {
      clearTimeout(this.hideTimeout);
      this.hideTimeout = null;
    }
  },
};

const csrfToken = document
  .querySelector("meta[name='csrf-token']")
  .getAttribute("content");
const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: { _csrf_token: csrfToken },
  uploaders: Uploaders,
  hooks: Hooks,
  dom: {
    onBeforeElUpdated: (fromEl, toEl) => {
      if (fromEl.tagName === "TEXTAREA") {
        toEl.style.width = fromEl.style.width;
        toEl.style.height = fromEl.style.height;
      }
      if (["DIALOG", "DETAILS"].indexOf(fromEl.tagName) >= 0) {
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

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
// eslint-disable-next-line no-undef
if (process.env.NODE_ENV === "development") {
  window.addEventListener(
    "phx:live_reload:attached",
    ({ detail: reloader }) => {
      // Enable server log streaming to client.
      // Disable with reloader.disableServerLogs()
      reloader.enableServerLogs();

      // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
      //
      //   * click with "c" key pressed to open at caller location
      //   * click with "d" key pressed to open at function component definition location
      let keyDown;
      window.addEventListener("keydown", (e) => (keyDown = e.key));
      window.addEventListener("keyup", (_e) => (keyDown = null));
      window.addEventListener(
        "click",
        (e) => {
          if (keyDown === "c") {
            e.preventDefault();
            e.stopImmediatePropagation();
            reloader.openEditorAtCaller(e.target);
          } else if (keyDown === "d") {
            e.preventDefault();
            e.stopImmediatePropagation();
            reloader.openEditorAtDef(e.target);
          }
        },
        true,
      );

      window.liveReloader = reloader;
    },
  );
}

window.addEventListener("phx:dispatch_change", (e) => {
  const el = document.getElementById(e.detail.id);
  if (el) {
    el.dispatchEvent(new Event("change", { bubbles: true }));
  }
});

observeMonthPolyfills();

initOfflineMap();

// connect if there are any LiveViews on the page
liveSocket.connect();

// A cached live map page can load without a socket; show it from the cache.
bootstrapOfflineMap(Mapbox);

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket;
