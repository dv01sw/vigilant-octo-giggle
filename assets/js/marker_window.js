import "./color_picker.js";
import {
  parseCoordinates,
  isCoordinatesParserSuccess,
} from "coordinate-formats";

import { formatLatLonDMS } from "./geospatial_calculations.js";
import { eventBus } from "./event_bus.js";

class ParserResults extends HTMLElement {
  constructor() {
    super();
    this._parsers = [];
    this._selectedLatLon = null;
    this._selectedIndex = 0;
  }

  set parsers(parserList) {
    this._parsers = parserList;
    if (this._parsers.length > 0) {
      const [lat, lon] = this._parsers[0].latLon;
      this._selectedLatLon = { lat, lon };
      this._selectedIndex = 0;
    } else {
      this._selectedLatLon = null;
      this._selectedIndex = -1;
    }
    this.render();
  }

  get selectedLatLon() {
    return this._selectedLatLon;
  }

  get selectedIndex() {
    return this._selectedIndex;
  }

  set selectedIndex(index) {
    if (index >= 0 && index < this._parsers.length) {
      this._selectedIndex = index;
      const [lat, lon] = this._parsers[index].latLon;
      this._selectedLatLon = { lat, lon };

      const radios = this.querySelectorAll('input[name="parser-choice"]');
      if (radios.length > index) {
        radios[index].checked = true;
        this.updateParseResultDisplay(`${lat},${lon}`);
      }
    }
  }
  render() {
    this.className = "text-sm mt-1 text-gray-500 dark:text-gray-400";
    this.innerHTML = "";

    if (this._parsers.length === 0) {
      this.innerHTML = "No matching coordinate format found.";
      this.classList.add("text-red-500");
      this._selectedLatLon = null;
      return;
    }

    if (this._parsers.length > 1) {
      this.appendChild(
        document.createTextNode("✓ Multiple formats found. Please select one:"),
      );
      this.appendChild(document.createElement("br"));

      this._parsers.forEach((parser, index) => {
        const [lat, lon] = parser.latLon;
        const label = document.createElement("label");
        label.className = "block";

        const radio = document.createElement("input");
        radio.type = "radio";
        radio.name = "parser-choice";
        radio.value = index;
        radio.checked = index === this._selectedIndex;
        radio.dataset.latlon = `${lat},${lon}`;

        radio.addEventListener("change", (e) => {
          const [lat, lon] = e.target.dataset.latlon.split(",").map(parseFloat);
          this._selectedLatLon = { lat, lon };
          this._selectedIndex = parseInt(e.target.value, 10);
          this.updateParseResultDisplay(e.target.dataset.latlon);
        });

        label.appendChild(radio);
        label.appendChild(document.createTextNode(` ${parser.format}`));
        this.appendChild(label);
      });
    } else {
      this.innerHTML = `✓ Using parser: ${this._parsers[0].format}<br>`;
    }

    const resultDiv = document.createElement("div");
    resultDiv.id = "parse-result";
    resultDiv.className = "mt-1";
    this.appendChild(resultDiv);
    this.resultDiv = resultDiv;

    if (this._selectedLatLon) {
      this.updateParseResultDisplay(
        `${this._selectedLatLon.lat},${this._selectedLatLon.lon}`,
      );
    }
  }

  updateParseResultDisplay(latLonString) {
    const [lat, lon] = latLonString.split(",").map(parseFloat);
    const decimal = `${lat.toFixed(4)}, ${lon.toFixed(4)}`;
    const dms = formatLatLonDMS(lat, lon);
    this.resultDiv.innerHTML = `Parsed as: ${dms} (${decimal})`;
    this.resultDiv.classList.remove("text-red-500");
  }
}

customElements.define("parser-results", ParserResults);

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

    this.colorPicker = document.getElementById("marker-color-picker");

    this.userEditedCoords = false;
    this.keyHandler = this.onKeyDown.bind(this);

    this.setupEventListeners();

    // The editMarker function is used from popups
    eventBus.on("marker:edit", (e) => {
      this.openMarkerWindow({ index: e.detail.index });
    });
    eventBus.on("marker:open", () => this.openMarkerWindow());
  }

  updateParserSuggestions(inputValue) {
    const matchingParsers = parseCoordinates(inputValue).filter(
      isCoordinatesParserSuccess,
    );
    this.parserSuggestions.parsers = matchingParsers;
  }

  setupEventListeners() {
    this.addMarkerBtn.addEventListener("click", () => {
      this.openMarkerWindow();
    });

    this.cancelPlaceMarkerBtn.addEventListener("click", () => {
      this.close();
    });

    this.markerCoordsInput.addEventListener("input", (e) => {
      this.userEditedCoords = true;
      this.updateParserSuggestions(e.target.value);
    });

    this.placeMarkerForm.addEventListener("submit", (e) => {
      e.preventDefault();
      const name = this.markerNameInput.value;
      const coordsStr = this.markerCoordsInput.value;
      const color = this.markerColorInput.value;
      const editIndex = this.markerEditIndexInput.value;

      const selectedCoords = this.parserSuggestions.selectedLatLon;
      const parserIndex = this.parserSuggestions.selectedIndex;

      let coords = null;
      if (selectedCoords) {
        coords = { lat: selectedCoords.lat, lng: selectedCoords.lon };
      }

      if (coords) {
        if (editIndex !== "") {
          const payload = {
            label: name,
            color: color,
            lngLat: coords,
            parserIndex: parserIndex,
          };
          if (this.userEditedCoords) {
            payload.coordinatesString = coordsStr;
          }
          eventBus.dispatch("marker:update", {
            index: parseInt(editIndex, 10),
            payload,
          });
        } else {
          eventBus.dispatch("marker:add_temporary", {
            lngLat: coords,
            color,
            label: name,
            coordinatesString: coordsStr,
            parserIndex,
          });
        }
        this.placeMarkerWindow.classList.add("hidden");
      }
    });
  }

  close() {
    this.placeMarkerWindow.classList.add("hidden");
    window.removeEventListener("keydown", this.keyHandler);
  }

  onKeyDown(e) {
    if (e.key === "Escape") {
      this.close();
    }
  }

  openMarkerWindow(options = {}) {
    this.placeMarkerForm.reset();
    this.parserSuggestions.parsers = [];
    this.userEditedCoords = false;

    if (options.index !== undefined) {
      const markerData = this.markerManager.getMarker(options.index);
      if (!markerData) return;
      this.markerWindowTitle.textContent = "Edit Marker";
      this.markerFormSubmitBtn.textContent = "Save Changes";
      this.markerNameInput.value = markerData.label;
      this.markerCoordsInput.value =
        markerData.coordinatesString || `${markerData.lat}, ${markerData.lng}`;
      this.updateParserSuggestions(this.markerCoordsInput.value);
      if (
        markerData.parserIndex !== undefined &&
        markerData.parserIndex !== null
      ) {
        this.parserSuggestions.selectedIndex = markerData.parserIndex;
      }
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
    window.addEventListener("keydown", this.keyHandler);
  }
}
