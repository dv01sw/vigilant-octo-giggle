import "./mapbox_marker_element.js";
import mapboxgl from "mapbox-gl";
import { popupTemplates } from "./popup_templates.js";
import { pixelAlignPopup } from "./popup_alignment.js";
import { eventBus } from "./event_bus.js";
import { loadFile } from "./file_tools.js";

const STORAGE_KEY = "tempMarkers";

export class MarkerManager {
  constructor(map) {
    this.map = map;
    this.tempMarkers = [];

    this._onRemoveMarker = (e) => this.removeMarker(e.detail.index);
    this._onEditMarker = (e) => {
      window.toolStateManager.setActiveTool("marker", {
        action: "edit",
        index: e.detail.index,
      });
    };
    this._onUpdateMarker = (e) =>
      this.updateMarker(e.detail.index, e.detail.payload);
    this._onAddTemporaryMarker = (e) => {
      const { lngLat, color, label, coordinatesString, parserIndex } = e.detail;
      this.addTemporaryMarker(
        lngLat,
        color,
        label,
        coordinatesString,
        parserIndex,
      );
    };
    this._onImportMarkers = () =>
      loadFile((content) => this.importPositions(content), "application/json");
    this._onExportMarkers = () => this.downloadExportFile();
    this._onRemoveAllMarkers = () => this.removeAllMarkers();
    this._onGetMarkerData = (e) => {
      const { index, callback } = e.detail;
      if (callback) callback(this.getMarker(index));
    };

    eventBus.on("marker:remove", this._onRemoveMarker);
    eventBus.on("marker:edit", this._onEditMarker);
    eventBus.on("marker:update", this._onUpdateMarker);
    eventBus.on("marker:get_data", this._onGetMarkerData);
    eventBus.on("marker:add_temporary", this._onAddTemporaryMarker);
    eventBus.on("markers:import", this._onImportMarkers);
    eventBus.on("markers:export", this._onExportMarkers);
    eventBus.on("markers:remove_all", this._onRemoveAllMarkers);
  }

  destroy() {
    this.tempMarkers.forEach((marker) => {
      if (marker) {
        marker.remove();
      }
    });
    this.tempMarkers = [];

    eventBus.off("marker:remove", this._onRemoveMarker);
    eventBus.off("marker:edit", this._onEditMarker);
    eventBus.off("marker:update", this._onUpdateMarker);
    eventBus.off("marker:get_data", this._onGetMarkerData);
    eventBus.off("marker:add_temporary", this._onAddTemporaryMarker);
    eventBus.off("markers:import", this._onImportMarkers);
    eventBus.off("markers:export", this._onExportMarkers);
    eventBus.off("markers:remove_all", this._onRemoveAllMarkers);
  }

  _saveMarkers() {
    const json = this.exportPositions();
    localStorage.setItem(STORAGE_KEY, json);
  }

  loadMarkers() {
    const jsonString = localStorage.getItem(STORAGE_KEY);
    if (jsonString) {
      this.importPositions(jsonString);
    }
  }

  _createMapboxMarker({
    lngLat,
    color,
    label,
    index,
    coordinatesString,
    parserIndex,
  }) {
    const el = document.createElement("mapbox-marker");
    el.setAttribute("color", color);
    if (label) el.setAttribute("label", label);
    if (coordinatesString)
      el.setAttribute("coordinates-string", coordinatesString);
    if (parserIndex !== null && parserIndex !== undefined)
      el.setAttribute("parser-index", parserIndex);

    const marker = new mapboxgl.Marker({
      element: el,
      anchor: "bottom",
      offset: [0, 5],
    })
      .setLngLat(lngLat)
      .addTo(this.map);

    const popup = pixelAlignPopup(
      new mapboxgl.Popup({
        closeButton: true,
        closeOnClick: false,
        offset: [0, -30],
      }),
    )
      .setHTML(
        popupTemplates.tempMarker({
          lat: lngLat.lat,
          lng: lngLat.lng,
          index,
          label,
          color: color,
          coordinatesString,
        }),
      )
      .addClassName("dark:text-black");

    popup.on("open", () => {
      const popupEl = popup.getElement();
      popupEl.addEventListener("click", (e) => {
        const action = e.target.dataset.action;
        if (action) {
          const id = e.target.dataset.id;
          eventBus.dispatch(action, { index: parseInt(id, 10) });
          // Manually close the popup for actions that will remove/replace it
          if (action === "marker:edit") {
            popup.remove();
          }
        }
      });
    });

    marker.setPopup(popup);
    return marker;
  }

  // Add a temporary marker at the given coordinates
  // skipSave: when true, do not persist to localStorage (useful during imports/tests)
  addTemporaryMarker(
    lngLat,
    color = "#FF0000",
    label = "",
    coordinatesString = null,
    parserIndex = 0,
    skipSave = false,
  ) {
    const index = this.tempMarkers.length;
    const marker = this._createMapboxMarker({
      lngLat,
      color,
      label,
      index,
      coordinatesString,
      parserIndex,
    });

    this.tempMarkers.push(marker);
    if (!skipSave) {
      this._saveMarkers();
    }
  }

  updateMarker(
    index,
    { label, color, lngLat, coordinatesString, parserIndex },
  ) {
    const oldMarker = this.tempMarkers[index];
    if (!oldMarker) return;

    const wasOpen = oldMarker.getPopup().isOpen();
    const oldEl = oldMarker.getElement();

    const newLngLat = lngLat || oldMarker.getLngLat();

    const newLabel =
      typeof label !== "undefined" ? label : oldEl.getAttribute("label");
    const newColor = color || oldEl.getAttribute("color");
    const newParserIndex =
      typeof parserIndex !== "undefined"
        ? parserIndex
        : oldEl.getAttribute("parser-index");
    const newCoordinatesString =
      typeof coordinatesString !== "undefined"
        ? coordinatesString
        : oldEl.getAttribute("coordinates-string");

    oldMarker.remove();

    const newMarker = this._createMapboxMarker({
      lngLat: newLngLat,
      color: newColor,
      label: newLabel,
      index: index,
      coordinatesString: newCoordinatesString,
      parserIndex: newParserIndex,
    });

    this.tempMarkers[index] = newMarker;

    if (wasOpen) {
      newMarker.togglePopup();
    }

    this._saveMarkers();
  }

  getMarker(index) {
    const marker = this.tempMarkers[index];
    if (marker) {
      const el = marker.getElement();
      const lngLat = marker.getLngLat();
      return {
        label: el.getAttribute("label"),
        color: el.getAttribute("color"),
        lat: lngLat.lat,
        lng: lngLat.lng,
        coordinatesString: el.getAttribute("coordinates-string"),
        parserIndex: parseInt(el.getAttribute("parser-index") || "0", 10),
      };
    }
    return null;
  }

  // Remove a temporary marker by index
  removeMarker(index) {
    const marker = this.tempMarkers[index];
    if (marker) {
      marker.remove();
      this.tempMarkers[index] = null;
    }
    this._saveMarkers();
  }

  // Remove all temporary markers
  removeAllMarkers() {
    if (
      confirm(
        "Are you sure you want to remove all markers? This cannot be undone.",
      )
    ) {
      this.tempMarkers.forEach((marker) => {
        if (marker) {
          marker.remove();
        }
      });
      this.tempMarkers = [];
      this._saveMarkers();
    }
  }

  // Import positions JSON and update the "cases" layer
  importPositions(jsonString) {
    try {
      const data = JSON.parse(jsonString);

      // Import new markers (skip saving during import to avoid test env issues with mocked elements)
      data.positions.forEach((item) => {
        item.selectedPossibleCoordinates.forEach((coord) => {
          const [lat, lon] = coord.latLon;
          this.addTemporaryMarker(
            { lng: lon, lat: lat },
            item.color || "#FF0000",
            item.label || "",
            item.coordinatesString,
            item.parserIndex,
            true,
          );
        });
      });
    } catch (e) {
      console.error("Import failed", e);
    }
  }

  // Export positions to JSON format
  exportPositions() {
    const positions = this.tempMarkers
      .map((marker, idx) => {
        if (!marker) return null;
        const el = marker.getElement();
        const { lng, lat } = marker.getLngLat();
        return {
          id: idx.toString(),
          color: el.getAttribute("color"),
          label: el.getAttribute("label"),
          coordinatesString: el.getAttribute("coordinates-string"),
          parserIndex: parseInt(el.getAttribute("parser-index") || "0", 10),
          selectedPossibleCoordinates: [{ latLon: [lat, lng], meta: {} }],
        };
      })
      .filter((p) => p);
    return JSON.stringify({ exportedAt: new Date().toISOString(), positions });
  }

  // Trigger download of positions JSON file
  downloadExportFile() {
    const json = this.exportPositions();
    const blob = new Blob([json], { type: "application/json" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `positions-${new Date().toISOString()}.json`;
    document.body.appendChild(a);
    a.click();
    a.remove();
    URL.revokeObjectURL(url);
  }
}
