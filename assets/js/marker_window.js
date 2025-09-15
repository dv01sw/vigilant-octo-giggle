import { ColorPicker } from "./color_picker.js";
import { CoordinateParser } from "./coordinate_parser.js";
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

    this.colorPicker = new ColorPicker(
      "marker-color-picker",
      "marker-color",
    );
    this.coordParser = new CoordinateParser();

    this.userEditedCoords = false;

    this.setupEventListeners();

    // The editMarker function is used from popups
    window.editMarker = (index) => {
      this.openMarkerWindow({ index });
    };
  }

  updateParseResult(inputValue, parserName) {
    const resultContainer =
      this.parserSuggestions.querySelector("#parse-result");
    if (!resultContainer) return;

    const coords = this.coordParser.parse(inputValue, parserName);
    if (coords) {
      const decimal = `${coords.lat.toFixed(4)}, ${coords.lng.toFixed(4)}`;
      const dms = formatLatLonDMS(coords.lat, coords.lng);
      resultContainer.innerHTML = `Parsed as: ${dms} (${decimal})`;
      resultContainer.classList.remove("text-red-500");
    } else {
      resultContainer.innerHTML = `Could not parse with ${parserName}.`;
      resultContainer.classList.add("text-red-500");
    }
  }

  updateParserSuggestions(inputValue) {
    const matchingParsers = this.coordParser.findParsers(inputValue);
    this.parserSuggestions.classList.remove("text-red-500");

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
        html += `
          <label class="block">
            <input type="radio" name="parser-choice" value="${parser.name}" ${checked}>
            ${parser.name}
          </label>
        `;
      });
    } else {
      html += `✓ Using parser: ${matchingParsers[0].name}<br>`;
    }
    html += `<div id="parse-result" class="mt-1"></div>`;
    this.parserSuggestions.innerHTML = html;

    if (matchingParsers.length > 1) {
      this.parserSuggestions
        .querySelectorAll('input[name="parser-choice"]')
        .forEach((radio) => {
          radio.addEventListener("change", (evt) => {
            this.updateParseResult(inputValue, evt.target.value);
          });
        });
    }

    this.updateParseResult(inputValue, matchingParsers[0].name);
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

    this.placeMarkerForm.addEventListener("submit", (e) => {
      e.preventDefault();
      const name = this.markerNameInput.value;
      const coordsStr = this.markerCoordsInput.value;
      const color = this.markerColorInput.value;
      const editIndex = this.markerEditIndexInput.value;
      const selectedParserRadio = this.parserSuggestions.querySelector(
        'input[name="parser-choice"]:checked',
      );
      const parserName = selectedParserRadio ? selectedParserRadio.value : null;
      const coords = this.coordParser.parse(coordsStr, parserName);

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
