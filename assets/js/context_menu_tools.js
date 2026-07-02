import { decimalToDMS } from "./geospatial_calculations.js";
import { eventBus } from "./event_bus.js";

export class ContextMenuTools {
  constructor(map) {
    this.map = map;
    this.contextMenu = document.createElement("div");
    this.contextMenu.className =
      "hidden absolute z-50 bg-white rounded-md shadow-lg py-0.5 min-w-[170px] overflow-hidden";
    this.contextMenu.id = "map-context-menu";
    this.map.getContainer().appendChild(this.contextMenu);

    this.menuItems = [
      {
        text: "Copy coordinates (Decimal)",
        icon: "mdi-content-copy",
        action: (lngLat) => {
          const coordText = `${lngLat.lat.toFixed(6)}, ${lngLat.lng.toFixed(
            6,
          )}`;
          navigator.clipboard
            .writeText(coordText)
            .then(() => {
              eventBus.dispatch("notification:show", {
                message: "Decimal coordinates copied to clipboard",
                type: "success"
              });
            })
            .catch((err) => {
              console.error("Could not copy text: ", err);
            });
        },
      },
      {
        text: "Copy coordinates (DMS)",
        icon: "mdi-content-copy",
        action: (lngLat) => {
          const latDMS = decimalToDMS(lngLat.lat, true);
          const lonDMS = decimalToDMS(lngLat.lng, false);
          const coordText = `${latDMS} ${lonDMS}`;
          navigator.clipboard
            .writeText(coordText)
            .then(() => {
              eventBus.dispatch("notification:show", {
                message: "DMS coordinates copied to clipboard",
                type: "success"
              });
            })
            .catch((err) => {
              console.error("Could not copy text: ", err);
            });
        },
      },
      {
        text: "Add marker here",
        icon: "mdi-map-marker-plus",
        action: (lngLat) => {
          eventBus.dispatch("marker:add_temporary", {
            lngLat,
            color: "#FF0000",
          });
        },
      },
      {
        text: "Measure distance",
        icon: "mdi-ruler",
        action: (lngLat) => {
          eventBus.dispatch("measurement:toggle", { lngLat });
        },
      },
    ];

    this.setupEventHandlers();
  }

  getMenuItems() {
    const items = [...this.menuItems];

    if (window.measurementTools?.measurementMode) {
      items.push({
        text: "Finish measurement",
        icon: "mdi-check",
        action: () => {
          eventBus.dispatch("measurement:finish");
        },
      });
    }

    if (
      this.measurementTarget?.measurementId &&
      this.measurementTarget.pointIndex !== null
    ) {
      items.push({
        text: "Delete measurement point",
        icon: "mdi-map-marker-remove",
        action: () => {
          eventBus.dispatch("measurement:delete_point", {
            measurementId: this.measurementTarget.measurementId,
            pointIndex: this.measurementTarget.pointIndex,
          });
        },
      });
    }

    if (window.measurementTools?.hasMeasurement?.()) {
      items.push({
        text: "Clear measurement",
        icon: "mdi-close",
        action: () => {
          if (this.measurementTarget?.measurementId) {
            eventBus.dispatch("measurement:delete", {
              measurementId: this.measurementTarget.measurementId,
            });
          } else {
            eventBus.dispatch("measurement:clear");
          }
        },
      });
    }

    return items;
  }

  buildMenu() {
    this.contextMenu.innerHTML = "";

    this.getMenuItems().forEach((item) => {
      const menuItem = document.createElement("div");
      menuItem.className =
        "px-3 py-1.5 text-xs text-gray-700 hover:bg-gray-100 flex items-center cursor-pointer";
      menuItem.innerHTML = `<span class="mdi ${item.icon} mr-1.5 text-[0.8rem]"></span> ${item.text}`;
      menuItem.addEventListener("click", () => {
        const lngLat = {
          lng: parseFloat(this.contextMenu.dataset.lng),
          lat: parseFloat(this.contextMenu.dataset.lat),
        };
        item.action(lngLat);
        this.hideMenu();
      });
      this.contextMenu.appendChild(menuItem);
    });
  }

  setupEventHandlers() {
    this.onContextMenu = (e) => {
      e.preventDefault();
      this.showMenu(e);
    };
    this.map.on("contextmenu", this.onContextMenu);

    // Handle long press on touch devices
    let pressTimer;
    this.onTouchStart = (e) => {
      // Skip multitouches
      if (e.originalEvent.touches && e.originalEvent.touches.length > 1) return;
      pressTimer = setTimeout(() => {
        e.preventDefault();
        const point = this.map.project(e.lngLat);
        this.showMenu({
          point: point,
          lngLat: e.lngLat,
        });
      }, 500); // 500ms for long press
    };
    this.map.on("touchstart", this.onTouchStart);

    this.clearTouchTimeout = () => {
      clearTimeout(pressTimer);
    };

    this.map.on("touchend", this.clearTouchTimeout);
    this.map.on("touchmove", this.clearTouchTimeout);

    this.onClick = () => {
      this.hideMenu();
    };
    this.map.on("click", this.onClick);
  }

  destroy() {
    if (this.map) {
      this.map.off("contextmenu", this.onContextMenu);
      this.map.off("touchstart", this.onTouchStart);
      this.map.off("touchend", this.clearTouchTimeout);
      this.map.off("touchmove", this.clearTouchTimeout);
      this.map.off("click", this.onClick);
    }
    if (this.contextMenu && this.contextMenu.parentNode) {
      this.contextMenu.parentNode.removeChild(this.contextMenu);
    }
  }

  showMenu(e) {
    this.measurementTarget = this.findMeasurementTarget(e.point);
    this.buildMenu();
    this.contextMenu.classList.add("block");
    this.contextMenu.style.left = `${e.point.x}px`;
    this.contextMenu.style.top = `${e.point.y}px`;
    this.contextMenu.classList.remove("hidden");
    this.contextMenu.dataset.lng = e.lngLat.lng;
    this.contextMenu.dataset.lat = e.lngLat.lat;
    this.currentLngLat = e.lngLat; // Store the LngLat object directly
  }

  findMeasurementTarget(point) {
    if (!this.map.queryRenderedFeatures) {
      return null;
    }

    const layers = [
      "measure-points-layer",
      "measure-line-layer",
      "measure-text-layer",
    ].filter((layer) => this.map.getLayer?.(layer));

    if (layers.length === 0) return null;

    const features = this.map.queryRenderedFeatures(point, {
      layers,
    });
    const feature = features.find((candidate) => candidate.properties?.measurementId);

    if (!feature) return null;

    return {
      measurementId: feature.properties.measurementId,
      pointIndex:
        feature.properties.pointIndex === undefined
          ? null
          : Number(feature.properties.pointIndex),
    };
  }

  hideMenu() {
    this.contextMenu.classList.remove("block");
    this.contextMenu.classList.add("hidden");
  }
}
