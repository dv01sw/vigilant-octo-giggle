import "./color_picker.js";
import { formatLatLonDMS } from "./geospatial_calculations.js";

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

  connectedCallback() {
    this.render();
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
