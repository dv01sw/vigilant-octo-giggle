/** @jest-environment jsdom */

import { toolStateManager } from "../js/tool_state_manager.js";

describe("plugin map tools", () => {
  afterEach(() => {
    toolStateManager.registerPluginTools([]);
    toolStateManager.setActiveTool(null, {}, "server");
  });

  it("registers and removes server tools from map extensions", () => {
    toolStateManager.registerPluginTools([
      { id: "example", path: "/live-map/example" },
    ]);

    expect(toolStateManager.tools.example).toEqual({
      type: "server",
      url: "/live-map/example",
    });

    toolStateManager.registerPluginTools([]);
    expect(toolStateManager.tools.example).toBeUndefined();
  });
});
