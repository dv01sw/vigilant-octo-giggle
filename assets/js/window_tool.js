import { eventBus } from "./event_bus.js";
import { toolStateManager } from "./tool_state_manager.js";

/**
 * Reusable logic for tool windows to react to the centralized ToolStateManager.
 * Toggles the 'hidden' class and optionally calls a callback when opened.
 */
export const registerToolVisibility = (hook, toolId, onOpened) => {
  hook.toolId = toolId;
  hook.handleToolStateChange = ({ detail: { activeTool, payload } }) => {
    if (activeTool === toolId) {
      console.log(`[ToolVisibility:${toolId}] Opening tool`);
      hook.el.classList.remove("hidden");
      if (onOpened) onOpened(payload);
    } else {
      hook.el.classList.add("hidden");
    }
  };
  eventBus.on("tool:state_changed", hook.handleToolStateChange);

  // Instantly sync state on mount to prevent race conditions
  const currentTool = toolStateManager.getActiveTool();
  if (currentTool === toolId) {
    hook.el.classList.remove("hidden");
    if (onOpened) onOpened(toolStateManager.getActiveToolPayload());
  }
};

export const unregisterToolVisibility = (hook) => {
  if (hook.handleToolStateChange) {
    eventBus.off("tool:state_changed", hook.handleToolStateChange);
  }
};

export const WindowTool = {
  mounted() {
    const toolId = this.el.dataset.toolId;
    if (!toolId) {
      console.error(
        "WindowTool hook requires a data-tool-id attribute",
        this.el,
      );
      return;
    }
    registerToolVisibility(this, toolId);
  },
  destroyed() {
    unregisterToolVisibility(this);
  },
};
