defmodule CaseManagerWeb.LiveMap.CoordinatesDisplay do
  use CaseManagerWeb, :html

  def render_coordinates(assigns) do
    ~H"""
    <div
      id="coordinates-display"
      class="fixed bottom-2 left-1/2 transform -translate-x-1/2 bg-white/80 px-3 py-1 rounded text-sm shadow dark:bg-gray-800/80 dark:text-white"
    >
      <span id="coordinates-text" phx-hook=".CoordinatesDisplay" phx-update="ignore">0, 0</span>
    </div>

    <script :type={Phoenix.LiveView.ColocatedHook} name=".CoordinatesDisplay">
      import { eventBus } from "@/js/event_bus.js";
      import { formatLatLonDMS } from "@/js/geospatial_calculations.js";

      export default {
        mounted() {
          this.handleMouseMove = (e) => {
            const { lngLat } = e.detail;
            const decimal = `${lngLat.lat.toFixed(4)}, ${lngLat.lng.toFixed(4)}`;
            const dms = formatLatLonDMS(lngLat.lat, lngLat.lng);
            this.el.textContent = `${dms} (${decimal})`;
          };
          eventBus.on("map:mousemove", this.handleMouseMove);
        },
        destroyed() {
          eventBus.off("map:mousemove", this.handleMouseMove);
        }
      }
    </script>
    """
  end
end
