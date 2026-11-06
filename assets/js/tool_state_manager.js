import { eventBus } from "./event_bus.js";

class ToolStateManager {
  constructor() {
    this.activeTool = null;
    this.activeToolPayload = {};
    this.tools = {
      marker: { type: "client", url: "/live-map/marker" },
      settings: { type: "client", url: "/live-map/settings" },
      playback: { type: "client", url: "/live-map/playback" },
    };
    this.pluginToolIds = [];

    // Ensure singleton behavior on window
    if (window.toolStateManager) {
      return window.toolStateManager;
    }
    window.toolStateManager = this;

    // Handle back/forward browser buttons
    window.addEventListener("popstate", (e) => {
      const state = e.state || {};
      this.setActiveTool(state.tool, state.payload, "history");
    });
  }

  registerPluginTools(extensions) {
    this.pluginToolIds.forEach((id) => delete this.tools[id]);
    this.pluginToolIds = extensions.map((extension) => extension.id);

    extensions.forEach(({ id, path }) => {
      this.tools[id] = { type: "server", url: path };
    });
  }

  setActiveTool(toolId, payload = {}, source = "user", pushEventFn = null) {
    // Don't do anything if state is already correct
    if (this.activeTool === toolId && source !== "server") {
      return;
    }

    this.activeTool = toolId;
    this.activeToolPayload = payload;

    const toolConfig = this.tools[this.activeTool];

    // Request server data for server-backed tools if pushEventFn is provided
    if (toolConfig && toolConfig.type === "server" && pushEventFn) {
      pushEventFn("activate_tool", {
        tool: this.activeTool,
        payload: this.activeToolPayload,
      });
    }

    // Update URL unless we are reacting to a history change (popstate)
    if (source !== "history") {
      const newUrl = toolConfig ? toolConfig.url : "/live-map";
      if (window.location.pathname !== newUrl) {
        history.pushState(
          { tool: this.activeTool, payload: this.activeToolPayload },
          "",
          newUrl,
        );
      }
    }

    // Notify all components of the state change
    eventBus.dispatch("tool:state_changed", {
      activeTool: this.activeTool,
      payload: this.activeToolPayload,
    });
  }

  getActiveTool() {
    return this.activeTool;
  }

  getActiveToolPayload() {
    return this.activeToolPayload;
  }
}

export const toolStateManager = new ToolStateManager();
