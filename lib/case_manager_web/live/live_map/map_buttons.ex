defmodule CaseManagerWeb.LiveMap.MapButtons do
  use Phoenix.Component

  attr :id, :string, required: true
  attr :action, :atom, required: true
  attr :current_live_action, :atom, required: true
  attr :icon, :string, required: true
  attr :title, :string, required: true
  attr :size, :string, values: ["lg", "xl"], default: "lg"

  attr :active_class, :string,
    default: "bg-blue-600 hover:bg-blue-500 dark:bg-blue-600 dark:hover:bg-blue-500"

  attr :inactive_class, :string,
    default: "bg-gray-600 hover:bg-blue-500 dark:bg-gray-700 dark:hover:bg-gray-600"

  attr :class, :string, default: ""
  attr :rest, :global

  def round_button(assigns) do
    ~H"""
    <button
      id={@id}
      phx-hook=".ToolButton"
      data-tool-id={@action}
      phx-update="ignore"
      class={[
        "btn btn-circle text-white focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2",
        @class,
        size_class(@size),
        if(@current_live_action == @action, do: @active_class, else: @inactive_class)
      ]}
      title={@title}
      data-active-class={@active_class}
      data-inactive-class={@inactive_class}
      {@rest}
    >
      <span class={"mdi " <> @icon}></span>
      <span class="sr-only">{@title}</span>
    </button>
    <script :type={Phoenix.LiveView.ColocatedHook} name=".ToolButton">
      import { eventBus } from "@/js/event_bus.js";
      import { toolStateManager } from "@/js/tool_state_manager.js";

      export default {
        mounted() {
          const toolId = this.el.dataset.toolId;
          const activeClasses = (this.el.dataset.activeClass || "").split(" ").filter(c => c);
          const inactiveClasses = (this.el.dataset.inactiveClass || "").split(" ").filter(c => c);

          this.el.addEventListener("click", () => {
            const payload = toolId === "marker" ? { action: "add" } : {};
            const currentTool = toolStateManager.getActiveTool();

            if (currentTool === toolId) {
              toolStateManager.setActiveTool(null, {}, "user", this.pushEvent.bind(this));
            } else {
              toolStateManager.setActiveTool(toolId, payload, "user", this.pushEvent.bind(this));
            }
          });

          this.handleToolChange = ({ detail: { activeTool } }) => {
            const isActive = activeTool === toolId;
            if (isActive) {
              this.el.classList.remove(...inactiveClasses);
              this.el.classList.add(...activeClasses);
            } else {
              this.el.classList.remove(...activeClasses);
              this.el.classList.add(...inactiveClasses);
            }
          };

          eventBus.on("tool:state_changed", this.handleToolChange);

          // Sync initial state
          const currentTool = toolStateManager.getActiveTool();
          this.handleToolChange({ detail: { activeTool: currentTool } });
        },
        destroyed() {
          eventBus.off("tool:state_changed", this.handleToolChange);
        }
      }
    </script>
    """
  end

  defp size_class("xl"), do: "btn-xl text-2xl"
  defp size_class("lg"), do: "btn-lg text-xl"

  attr :id, :string, required: true
  attr :icon, :string, required: true
  attr :title, :string, required: true
  attr :class, :string, default: ""
  attr :rest, :global

  def menu_button(assigns) do
    ~H"""
    <button
      id={@id}
      class={[
        "btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3",
        @class
      ]}
      {@rest}
    >
      <span class={"mdi " <> @icon}></span>
      <span>{@title}</span>
    </button>
    """
  end
end
