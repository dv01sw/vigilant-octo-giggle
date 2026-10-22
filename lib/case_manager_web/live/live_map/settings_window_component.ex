defmodule CaseManagerWeb.LiveMap.SettingsWindowComponent do
  use CaseManagerWeb, :live_component

  def render(assigns) do
    ~H"""
    <div
      id="settings-window-container"
      class="card w-96 bg-base-100 shadow-xl fixed top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 z-50"
      style={if @live_action != :settings, do: "display: none;", else: "display: block;"}
      phx-hook=".Settings"
      phx-update="ignore"
      data-hide={Phoenix.LiveView.JS.hide()}
      data-tool-id="settings"
    >
      <div class="card-body">
        <h3 class="text-lg font-bold mb-4">Settings</h3>
        <div class="mb-4">
          <label for="timezone-select" class="block text-sm font-medium mb-1">Timezone</label>
          <select
            id="timezone-select"
            class="select select-bordered select-sm w-full"
            data-key="timeZone"
          >
            <option value="utc">UTC</option>
            <option value="browser">Browser</option>
          </select>
        </div>

        <h4 class="text-md font-bold mb-2 mt-4">Points and Track Visibility</h4>
        <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">
          Control the visibility of vessel icons and their historical tracks.
        </p>
        <table class="w-full text-sm text-left">
          <thead class="text-xs uppercase">
            <tr>
              <th scope="col" class="py-3"></th>
              <th scope="col" class="py-3 text-right">Icon</th>
              <th scope="col" class="py-3 text-right">Track</th>
              <th scope="col" class="py-3 text-right">Track Time (h)</th>
            </tr>
          </thead>
          <tbody>
            <%= for item <- settings_config() do %>
              <.render_row item={item} />
            <% end %>
          </tbody>
        </table>
        <div class="flex justify-end mt-4">
          <button
            phx-click={
              Phoenix.LiveView.JS.hide(to: "#settings-window-container")
              |> CaseManagerWeb.LiveMap.EventBus.dispatch("window:close", %{id: "settings"})
              |> CaseManagerWeb.LiveMap.EventBus.push_local_state(~p"/live-map")
            }
            class="btn btn-primary btn-soft"
          >
            Done
          </button>
        </div>
      </div>
      <script :type={Phoenix.LiveView.ColocatedHook} name=".Settings">
        import { settingsProvider, TIME_ZONE, VISIBILITY } from "@/js/settings_provider"

        export default {
          mounted() {
            this.syncFromProvider()

            // Listen for changes from outside (e.g. quick toggle)
            window.eventBus.on("settings:changed", (e) => {
               this.syncFromProvider()
            })

            window.eventBus.on("window:open", (e) => {
              if (e.detail.id === "settings") {
                this.el.style.display = "block";
              } else {
                this.el.style.display = "none";
              }
            })

            window.eventBus.on("window:close", (e) => {
              if (e.detail.id === "settings") {
                this.el.style.display = "none";
              }
            })

            window.addEventListener("phx:page-loading-start", (info) => {
              if (!info.detail.to.endsWith("/live-map/settings")) {
                if (window.liveSocket && this.el.getAttribute("data-hide")) {
                  window.liveSocket.execJS(this.el, this.el.getAttribute("data-hide"))
                } else {
                  this.el.style.display = "none"
                }
              }
            })

            this.el.addEventListener("change", (e) => {
              const key = e.target.dataset.key
              const category = e.target.dataset.category
              const type = e.target.dataset.type

              if (category && type) {
                // Handle category-wide toggles
                this.handleCategoryToggle(category, type, e.target.checked)
              } else if (key) {
                // Handle individual settings
                let value = e.target.type === "checkbox" ? e.target.checked : parseInt(e.target.value, 10)
                if (e.target.id === "timezone-select") value = e.target.value
                settingsProvider.set(key, value, "settingsWindow")
              }
            })

            this.el.addEventListener("input", (e) => {
               if (e.target.classList.contains("category-track-time")) {
                 this.handleCategoryTrackTime(e.target.dataset.category, parseInt(e.target.value, 10))
               }
            })
          },

          updated() {
            this.syncFromProvider()
          },

          handleCategoryToggle(category, type, isChecked) {
            const settings = settingsProvider.get()
            const subCategories = Object.keys(settings[VISIBILITY][category])
            subCategories.forEach((subCategory) => {
              settingsProvider.set(`${VISIBILITY}.${category}.${subCategory}.${type}`, isChecked, "settingsWindow")
            })
            this.syncFromProvider()
          },

          handleCategoryTrackTime(category, value) {
            const settings = settingsProvider.get()
            const subCategories = Object.keys(settings[VISIBILITY][category])
            subCategories.forEach((subCategory) => {
              settingsProvider.set(`${VISIBILITY}.${category}.${subCategory}.trackWindow`, value, "settingsWindow")
            })
            this.syncFromProvider()
          },

          syncFromProvider() {
            const settings = settingsProvider.get()

            // Sync Timezone
            const tzSelect = this.el.querySelector("#timezone-select")
            if (tzSelect) tzSelect.value = settings[TIME_ZONE]

            // Sync individual inputs
            this.el.querySelectorAll("input[data-key]").forEach(input => {
              const keys = input.dataset.key.split(".")
              let value = settings
              keys.forEach(k => { value = value[k] })

              if (input.type === "checkbox") {
                input.checked = !!value
              } else {
                input.value = value
              }
            })

            // Sync category toggles
            this.el.querySelectorAll(".category-toggle").forEach(checkbox => {
              const { category, type } = checkbox.dataset
              const subSettings = Object.values(settings[VISIBILITY][category]).map(s => s[type])
              const all = subSettings.every(s => s)
              const none = subSettings.every(s => !s)

              checkbox.checked = all
              checkbox.indeterminate = !all && !none
            })

            // Sync category track time (if all same)
            this.el.querySelectorAll(".category-track-time").forEach(input => {
               const { category } = input.dataset
               const trackWindows = Object.values(settings[VISIBILITY][category]).map(s => s.trackWindow)
               const allSame = trackWindows.every(val => val === trackWindows[0])
               input.value = allSame ? trackWindows[0] : ""
            })
          }
        }
      </script>
    </div>
    """
  end

  # %{type: :setting, label: "Other", category: "aircrafts", sub: "other"}, when general aviation is ready
  defp settings_config do
    [
      %{type: :header, label: "Aircrafts", category: "aircrafts"},
      %{type: :setting, label: "NGO", category: "aircrafts", sub: "ngo"},
      %{type: :setting, label: "State", category: "aircrafts", sub: "state"},
      %{type: :spacer},
      %{type: :header, label: "Ships", category: "ships"},
      %{type: :setting, label: "NGO", category: "ships", sub: "ngo"},
      %{type: :setting, label: "Other", category: "ships", sub: "other"}
    ]
  end

  defp render_row(%{item: %{type: :spacer}} = assigns) do
    ~H"""
    <tr>
      <td colspan="4" class="py-4"></td>
    </tr>
    """
  end

  defp render_row(%{item: %{type: :header}} = assigns) do
    ~H"""
    <tr class="border-b dark:border-gray-700">
      <th class="py-2 font-bold">{@item.label}</th>
      <td class="py-2 text-right">
        <input
          type="checkbox"
          data-category={@item.category}
          data-type="point"
          class="checkbox checkbox-sm category-toggle focus:ring-2 focus:ring-blue-500"
        />
      </td>
      <td class="py-2 text-right">
        <input
          type="checkbox"
          data-category={@item.category}
          data-type="track"
          class="checkbox checkbox-sm category-toggle focus:ring-2 focus:ring-blue-500"
        />
      </td>
      <td class="py-2 text-right">
        <input
          type="number"
          min="1"
          class="input input-bordered input-sm w-20 text-center category-track-time"
          data-category={@item.category}
        />
      </td>
    </tr>
    """
  end

  defp render_row(%{item: %{type: :setting} = item} = assigns) do
    assigns =
      assign(assigns,
        key_prefix: "visibility.#{item.category}.#{item.sub}"
      )

    ~H"""
    <tr class="border-b last:border-0 dark:border-gray-700">
      <td class="py-2">{@item.label}</td>
      <td class="py-2 text-right">
        <input
          type="checkbox"
          data-key={"#{@key_prefix}.point"}
          class="checkbox checkbox-sm focus:ring-2 focus:ring-blue-500"
        />
      </td>
      <td class="py-2 text-right">
        <input
          type="checkbox"
          data-key={"#{@key_prefix}.track"}
          class="checkbox checkbox-sm focus:ring-2 focus:ring-blue-500"
        />
      </td>
      <td class="py-2 text-right">
        <input
          type="number"
          min="1"
          class="input input-bordered input-sm w-20 text-center"
          data-key={"#{@key_prefix}.trackWindow"}
        />
      </td>
    </tr>
    """
  end
end
