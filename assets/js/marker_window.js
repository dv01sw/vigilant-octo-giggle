import { ColorPicker } from "./color_picker.js";
import {
  parseCoordinates,
  isCoordinatesParserSuccess,
} from "coordinate-formats";

import { formatLatLonDMS } from "./geospatial_calculations.js";

export class MarkerWindow {
  constructor(markerManager) {
    this.markerManager = markerManager;
    this.addMarkerBtn = document.getElementById("add-marker-btn");
    this.placeMarkerWindow = document.getElementById("place-marker-window");
    this.cancelPlaceMarkerBtn = document.getElementById("cancel-place-marker");
    this.placeMarkerForm = document.getElementById("place-marker-form");
    this.markerNameInput = document.getElementById("marker-name");
    this.markerCoordsInput = document.getElementById("marker-coords");
    this.markerColorInput = document.getElementById("marker-color");
    this.markerEditIndexInput = document.getElementById("marker-edit-index");
    this.parserSuggestions = document.getElementById("parser-suggestions");
    this.markerWindowTitle = document.getElementById("marker-window-title");
    this.markerFormSubmitBtn = document.getElementById(
      "marker-form-submit-btn",
    );

    this.colorPicker = new ColorPicker("marker-color-picker", "marker-color");

    this.userEditedCoords = false;

    this.setupEventListeners();

    // The editMarker function is used from popups
    window.editMarker = (index) => {
      this.openMarkerWindow({ index });
    };
  }

  updateParserSuggestions(inputValue) {
    const matchingParsers = parseCoordinates(inputValue).filter(
      isCoordinatesParserSuccess,
    );
    this.parserSuggestions.classList.remove("text-red-500");
    delete this.parserSuggestions.dataset.latlon;

    if (matchingParsers.length === 0) {
      this.parserSuggestions.innerHTML = "No matching coordinate format found.";
      this.parserSuggestions.classList.add("text-red-500");
      return;
    }

    let html = "";
    if (matchingParsers.length > 1) {
      html += "✓ Multiple formats found. Please select one:<br>";
      matchingParsers.forEach((parser, index) => {
        const checked = index === 0 ? "checked" : "";
        const [lat, lon] = parser.latLon;
        html += `
          <label class="block">
            <input type="radio" name="parser-choice" value="${index}" ${checked} data-latlon="${lat},${lon}">
            ${parser.format}
          </label>
        `;
      });
    } else {
      html += `✓ Using parser: ${matchingParsers[0].format}<br>`;
    }
    html += `<div id="parse-result" class="mt-1"></div>`;
    this.parserSuggestions.innerHTML = html;

    if (matchingParsers.length > 1) {
      const firstRadio = this.parserSuggestions.querySelector(
        'input[name="parser-choice"]',
      );
      this.updateParseResultDisplay(firstRadio.dataset.latlon);
    } else {
      const [lat, lon] = matchingParsers[0].latLon;
      const latLonString = `${lat},${lon}`;
      this.parserSuggestions.dataset.latlon = latLonString;
      this.updateParseResultDisplay(latLonString);
    }
  }

  updateParseResultDisplay(latLonString) {
    const resultContainer =
      this.parserSuggestions.querySelector("#parse-result");
    if (!resultContainer) return;

    if (latLonString) {
      const [lat, lon] = latLonString.split(",").map(parseFloat);
      const decimal = `${lat.toFixed(4)}, ${lon.toFixed(4)}`;
      const dms = formatLatLonDMS(lat, lon);
      resultContainer.innerHTML = `Parsed as: ${dms} (${decimal})`;
      resultContainer.classList.remove("text-red-500");
    } else {
      resultContainer.innerHTML = "Could not parse.";
      resultContainer.classList.add("text-red-500");
    }
  }

  setupEventListeners() {
    this.addMarkerBtn.addEventListener("click", () => {
      this.openMarkerWindow();
    });

    this.cancelPlaceMarkerBtn.addEventListener("click", () => {
      this.placeMarkerWindow.classList.add("hidden");
    });

    this.markerCoordsInput.addEventListener("input", (e) => {
      this.userEditedCoords = true;
      this.updateParserSuggestions(e.target.value);
    });

    this.parserSuggestions.addEventListener("change", (e) => {
      if (e.target.name === "parser-choice") {
        this.updateParseResultDisplay(e.target.dataset.latlon);
      }
    });

    this.placeMarkerForm.addEventListener("submit", (e) => {
      e.preventDefault();
      const name = this.markerNameInput.value;
      const coordsStr = this.markerCoordsInput.value;
      const color = this.markerColorInput.value;
      const editIndex = this.markerEditIndexInput.value;
      const selectedParserRadio = this.parserSuggestions.querySelector(
        'input[name="parser-choice"]:checked',
      );

      let latLonString;
      if (selectedParserRadio) {
        latLonString = selectedParserRadio.dataset.latlon;
      } else {
        latLonString = this.parserSuggestions.dataset.latlon;
      }

      let coords = null;
      if (latLonString) {
        const [lat, lon] = latLonString.split(",").map(parseFloat);
        coords = { lat: lat, lng: lon };
      }

      if (coords) {
        if (editIndex !== "") {
          const payload = {
            label: name,
            color: color,
            lngLat: coords,
          };
          if (this.userEditedCoords) {
            payload.coordinatesString = coordsStr;
          }
          this.markerManager.updateMarker(parseInt(editIndex, 10), payload);
        } else {
          this.markerManager.addTemporaryMarker(coords, color, name, coordsStr);
        }
        this.placeMarkerWindow.classList.add("hidden");
      } else {
        this.parserSuggestions.textContent =
          "Invalid coordinates. Please check the format.";
        this.parserSuggestions.classList.add("text-red-500");
      }
    });
  }

  openMarkerWindow(options = {}) {
    this.placeMarkerForm.reset();
    this.parserSuggestions.textContent = "";
    this.parserSuggestions.classList.remove("text-red-500");
    this.userEditedCoords = false;

    if (options.index !== undefined) {
      const markerData = this.markerManager.getMarker(options.index);
      if (!markerData) return;
      this.markerWindowTitle.textContent = "Edit Marker";
      this.markerFormSubmitBtn.textContent = "Save Changes";
      this.markerNameInput.value = markerData.label;
      this.markerCoordsInput.value =
        markerData.coordinatesString || `${markerData.lat}, ${markerData.lng}`;
      this.markerEditIndexInput.value = options.index;
      this.colorPicker.setColor(markerData.color);
    } else {
      this.markerWindowTitle.textContent = "Place Marker";
      this.markerFormSubmitBtn.textContent = "Place Marker";
      this.markerEditIndexInput.value = "";
      if (options.lngLat) {
        this.markerCoordsInput.value = `${options.lngLat.lat}, ${options.lngLat.lng}`;
      }
    }
    this.placeMarkerWindow.classList.remove("hidden");
  }
}
