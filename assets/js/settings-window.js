import { eventBus } from "./event_bus.js";
import {
  settingsProvider,
  TIME_ZONE,
  VISIBILITY,
} from "./settings_provider.js";

const trackWindowLimits = {
  aircrafts: {
    ngo: 12,
    state: 12,
    other: 12,
  },
  ships: {
    ngo: 36,
    other: 12,
  },
};

const settingsConfig = [
  {
    type: "header",
    label: "Aircrafts",
  },
  {
    type: "setting",
    label: "NGO",
    key: "aircrafts.ngo",
  },
  {
    type: "setting",
    label: "State",
    key: "aircrafts.state",
  },
  // {
  //   type: "setting",
  //   label: "Other",
  //   key: "aircrafts.other",
  // },
  {
    type: "spacer",
  },
  {
    type: "header",
    label: "Ships",
  },
  {
    type: "setting",
    label: "NGO",
    key: "ships.ngo",
  },
  {
    type: "setting",
    label: "Other",
    key: "ships.other",
  },
];

class SettingsWindow extends HTMLElement {
  constructor() {
    super();
    this.settings = settingsProvider.get();
  }

  connectedCallback() {
    this.render();
    this.setupEventListeners();

    eventBus.on("settings:changed", (e) => {
      this.settings = settingsProvider.get();

      // If the change originated from this window, don't re-render.
      // This prevents losing focus on input elements.
      if (e.detail.origin === "settingsWindow") {
        return;
      }

      this.render();
      this.setupEventListeners();
    });

    eventBus.on("quick-toggle:changed", () => {
      this.settings = settingsProvider.get();
      this.render();
      this.setupEventListeners();
    });

    this.keyHandler = this.onKeyDown.bind(this);
    window.addEventListener("keydown", this.keyHandler);
  }

  disconnectedCallback() {
    window.removeEventListener("keydown", this.keyHandler);
  }

  onKeyDown(e) {
    if (e.key === "Escape") {
      const container = this.closest("#settings-window-container");
      if (container) {
        this.close();
      }
    }
  }

  close() {
    const container = this.closest("#settings-window-container");
    if (container) {
      container.classList.add("hidden");
      container.style.display = "";
    }
  }

  render() {
    this.innerHTML = `
      <h3 class="text-lg font-bold mb-4">Settings</h3>
      <div class="mb-4">
        <label for="timezone-select" class="block text-sm font-medium mb-1">Timezone</label>
        <select id="timezone-select" class="select select-bordered select-sm w-full">
          <option value="utc" ${
            this.settings[TIME_ZONE] === "utc" ? "selected" : ""
          }>UTC</option>
          <option value="browser" ${
            this.settings[TIME_ZONE] === "browser" ? "selected" : ""
          }>Browser</option>
        </select>
      </div>

      <h4 class="text-md font-bold mb-2 mt-4">Points and Track Visibility</h4>
      <p class="text-sm text-gray-600 dark:text-gray-400 mb-4">
        Control the visibility of vessel icons and their historical tracks. For each vessel type and sub type you can set whether to show the icon, the track, and how much hours to show.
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
          ${settingsConfig.map((item) => this.renderRow(item)).join("")}
        </tbody>
      </table>
       <div class="flex justify-end mt-4">
          <button id="settings-close-btn" class="btn btn-sm">Close</button>
       </div>
    `;

    this.querySelectorAll(".category-toggle").forEach((checkbox) => {
      const category = checkbox.dataset.category;
      const type = checkbox.dataset.type;
      const settings = Object.values(this.settings[VISIBILITY][category]).map(
        (s) => s[type],
      );
      const all = settings.every((s) => s);
      const none = settings.every((s) => !s);
      if (!all && !none) {
        checkbox.indeterminate = true;
      }
    });
  }

  renderRow(item) {
    if (item.type === "spacer") {
      return `<tr><td colspan="4" class="py-4"></td></tr>`;
    }
    if (item.type === "header") {
      const category = item.label.toLowerCase();
      const pointSettings = Object.values(
        this.settings[VISIBILITY][category],
      ).map((s) => s.point);
      const allPoint = pointSettings.every((p) => p);

      const trackSettings = Object.values(
        this.settings[VISIBILITY][category],
      ).map((s) => s.track);
      const allTrack = trackSettings.every((t) => t);

      const trackWindows = Object.values(
        this.settings[VISIBILITY][category],
      ).map((s) => s.trackWindow);
      const allSame = trackWindows.every((val) => val === trackWindows[0]);
      const trackWindowValue = allSame ? trackWindows[0] : "";

      const subCategoryKeys = Object.keys(this.settings[VISIBILITY][category]);
      const maxTrackTime = Math.min(
        ...subCategoryKeys.map((key) => trackWindowLimits[category][key]),
      );

      return `
        <tr class="border-b dark:border-gray-700">
          <th class="py-2 font-bold">${item.label}</th>
          <td class="py-2 text-right"><input type="checkbox" data-category="${category}" data-type="point" ${
            allPoint ? "checked" : ""
          } class="checkbox checkbox-sm category-toggle focus:ring-2 focus:ring-blue-500"></td>
          <td class="py-2 text-right"><input type="checkbox" data-category="${category}" data-type="track" ${
            allTrack ? "checked" : ""
          } class="checkbox checkbox-sm category-toggle focus:ring-2 focus:ring-blue-500"></td>
          <td class="py-2 text-right"><input type="number" min="1" max="${maxTrackTime}" class="input input-bordered input-sm w-20 text-center category-track-time" data-category="${category}" value="${trackWindowValue}"></td>
        </tr>
      `;
    }

    const [category, subCategory] = item.key.split(".");
    const setting = this.settings[VISIBILITY][category][subCategory];
    const isLast =
      settingsConfig.findIndex((i) => i.key === item.key) ===
        settingsConfig.length - 1 ||
      settingsConfig[settingsConfig.findIndex((i) => i.key === item.key) + 1]
        .type !== "setting";

    return `
      <tr class="${isLast ? "" : "border-b dark:border-gray-700"}">
        <td class="py-2">${item.label}</td>
        <td class="py-2 text-right"><input type="checkbox" data-key="${VISIBILITY}.${category}.${subCategory}.point" ${
          setting.point ? "checked" : ""
        } class="checkbox checkbox-sm focus:ring-2 focus:ring-blue-500"></td>
        <td class="py-2 text-right"><input type="checkbox" data-key="${VISIBILITY}.${category}.${subCategory}.track" ${
          setting.track ? "checked" : ""
        } class="checkbox checkbox-sm focus:ring-2 focus:ring-blue-500"></td>
        <td class="py-2 text-right"><input type="number" min="1" max="${
          trackWindowLimits[category][subCategory]
        }" class="input input-bordered input-sm w-20 text-center" data-key="${VISIBILITY}.${category}.${subCategory}.trackWindow" value="${
          setting.trackWindow
        }"></td>
      </tr>
    `;
  }

  setupEventListeners() {
    this.querySelector("#settings-close-btn").addEventListener("click", () => {
      this.close();
    });

    this.querySelectorAll(".category-toggle").forEach((checkbox) => {
      checkbox.addEventListener("change", (e) => {
        const category = e.target.dataset.category;
        const type = e.target.dataset.type;
        const isChecked = e.target.checked;
        const subCategories = Object.keys(this.settings[VISIBILITY][category]);
        subCategories.forEach((subCategory) => {
          settingsProvider.set(
            `${VISIBILITY}.${category}.${subCategory}.${type}`,
            isChecked,
            "settingsWindow",
          );
          const individualCheckbox = this.querySelector(
            `input[data-key="${VISIBILITY}.${category}.${subCategory}.${type}"]`,
          );
          if (individualCheckbox) {
            individualCheckbox.checked = isChecked;
          }
        });
      });
    });

    this.querySelectorAll(".category-track-time").forEach((input) => {
      input.addEventListener("input", (e) => {
        const category = e.target.dataset.category;
        const value = parseInt(e.target.value, 10);
        const subCategories = Object.keys(this.settings[VISIBILITY][category]);
        subCategories.forEach((subCategory) => {
          settingsProvider.set(
            `${VISIBILITY}.${category}.${subCategory}.trackWindow`,
            value,
            "settingsWindow",
          );
          const individualInput = this.querySelector(
            `input[data-key="${VISIBILITY}.${category}.${subCategory}.trackWindow"]`,
          );
          if (individualInput) {
            individualInput.value = value;
          }
        });
      });
    });

    this.querySelector("#timezone-select").addEventListener("change", (e) => {
      settingsProvider.set(TIME_ZONE, e.target.value, "settingsWindow");
    });

    this.querySelectorAll("input[type=checkbox]").forEach((checkbox) => {
      checkbox.addEventListener("change", (e) => {
        if (e.target.dataset.key) {
          settingsProvider.set(
            e.target.dataset.key,
            e.target.checked,
            "settingsWindow",
          );
        }
      });
    });

    this.querySelectorAll("input[type=number]").forEach((input) => {
      input.addEventListener("input", (e) => {
        if (e.target.dataset.key) {
          settingsProvider.set(
            e.target.dataset.key,
            parseInt(e.target.value, 10),
            "settingsWindow",
          );
        }
      });
    });
  }
}

customElements.define("settings-window", SettingsWindow);
