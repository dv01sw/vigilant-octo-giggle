import "./mapbox_marker_element.js";
import mapboxgl from "mapbox-gl";
import { popupTemplates } from "./popup_templates.js";
import { eventBus } from "./event_bus.js";

const STORAGE_KEY = "tempMarkers";

export class MarkerManager {
  constructor(map) {
    this.map = map;
    this.tempMarkers = []; // holds objects { marker, color, label }

    eventBus.on("marker:remove", (e) => this.removeMarker(e.detail.index));
    eventBus.on("marker:update", (e) =>
      this.updateMarker(e.detail.index, e.detail.payload),
    );
    eventBus.on("marker:add_temporary", (e) => {
      const { lngLat, color, label, coordinatesString, parserIndex } = e.detail;
      this.addTemporaryMarker(
        lngLat,
        color,
        label,
        coordinatesString,
        parserIndex,
      );
    });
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

  _createMapboxMarker({ lngLat, color, label, index, coordinatesString }) {
    const el = document.createElement("mapbox-marker");
    el.setAttribute("color", color);
    if (label) {
      el.setAttribute("label", label);
    }
    const marker = new mapboxgl.Marker({
      element: el,
      anchor: "bottom",
    })
      .setLngLat(lngLat)
      .addTo(this.map);

    const popup = new mapboxgl.Popup({
      closeButton: true,
      closeOnClick: false,
      offset: [0, -30],
    }).setHTML(
      popupTemplates.tempMarker({
        lat: lngLat.lat,
        lng: lngLat.lng,
        index,
        label,
        color: color,
        coordinatesString,
      }),
    );

    marker.setPopup(popup);
    marker._label = label;
    marker._coordinatesString = coordinatesString;
    return marker;
  }

  // Add a temporary marker at the given coordinates
  addTemporaryMarker(
    lngLat,
    color = "#FF0000",
    label = "",
    coordinatesString = null,
    parserIndex = 0,
  ) {
    const index = this.tempMarkers.length;
    const marker = this._createMapboxMarker({
      lngLat,
      color,
      label,
      index,
      coordinatesString,
    });

    const entry = {
      marker,
      color,
      label,
      parserIndex,
    };

    this.tempMarkers.push(entry);
    this._saveMarkers();
  }

  updateMarker(
    index,
    { label, color, lngLat, coordinatesString, parserIndex },
  ) {
    const entry = this.tempMarkers[index];
    if (!entry) return;

    const wasOpen = entry.marker.getPopup().isOpen();
    const newLngLat = lngLat || entry.marker.getLngLat();
    entry.marker.remove();

    entry.label = typeof label !== "undefined" ? label : entry.label;
    entry.color = color || entry.color;
    entry.parserIndex =
      typeof parserIndex !== "undefined" ? parserIndex : entry.parserIndex;

    const finalCoordinatesString =
      typeof coordinatesString !== "undefined"
        ? coordinatesString
        : entry.marker._coordinatesString;

    const newMarker = this._createMapboxMarker({
      lngLat: newLngLat,
      color: entry.color,
      label: entry.label,
      index: index,
      coordinatesString: finalCoordinatesString,
    });

    entry.marker = newMarker;

    if (wasOpen) {
      newMarker.togglePopup();
    }

    this._saveMarkers();
  }

  getMarker(index) {
    if (this.tempMarkers[index]) {
      const entry = this.tempMarkers[index];
      const lngLat = entry.marker.getLngLat();
      return {
        label: entry.label,
        color: entry.color,
        lat: lngLat.lat,
        lng: lngLat.lng,
        coordinatesString: entry.marker._coordinatesString,
        parserIndex: entry.parserIndex,
      };
    }
    return null;
  }

  // Remove a temporary marker by index
  removeMarker(index) {
    if (this.tempMarkers[index]) {
      this.tempMarkers[index].marker.remove();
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
      this.tempMarkers.forEach((entry) => {
        if (entry && entry.marker) {
          entry.marker.remove();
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

      // Import new markers
      data.positions.forEach((item) => {
        item.selectedPossibleCoordinates.forEach((coord) => {
          const [lat, lon] = coord.latLon;
          this.addTemporaryMarker(
            { lng: lon, lat: lat },
            item.color || "#FF0000",
            item.label || "",
            item.coordinatesString,
            item.parserIndex,
          );
        });
      });
    } catch (e) {
      console.error("Import failed", e);
    }
  }

  // Open file picker and import JSON
  importFromFile() {
    const input = document.createElement("input");
    input.type = "file";
    input.accept = "application/json";
    input.onchange = (e) => {
      const file = e.target.files[0];
      const reader = new FileReader();
      reader.onload = () => this.importPositions(reader.result);
      reader.readAsText(file);
    };
    input.click();
  }

  // Export positions to JSON format
  exportPositions() {
    const positions = this.tempMarkers
      .map((entry, idx) => {
        if (!entry) return null;
        const { lng, lat } = entry.marker.getLngLat();
        return {
          id: idx.toString(),
          color: entry.color,
          label: entry.label,
          coordinatesString: entry.marker._coordinatesString,
          parserIndex: entry.parserIndex,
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
