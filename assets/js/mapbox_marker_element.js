class MapboxMarker extends HTMLElement {
  constructor() {
    super();
    this.attachShadow({ mode: "open" });
    this.themeChangeHandler = this.handleThemeChange.bind(this);
  }

  connectedCallback() {
    this.color = this.getAttribute("color") || "#FF0000";
    this.label = this.getAttribute("label") || "";
    this.coordinatesString = this.getAttribute("coordinates-string") || null;
    this.parserIndex = this.getAttribute("parser-index") || "0";

    this.render();
    window.addEventListener("theme-changed", this.themeChangeHandler);
    this.updateTheme(document.documentElement.classList.contains("dark"));
  }

  disconnectedCallback() {
    window.removeEventListener("theme-changed", this.themeChangeHandler);
  }

  handleThemeChange(event) {
    this.updateTheme(event.detail.isDark);
  }

  updateTheme(isDark) {
    if (this.shadowRoot) {
      const label = this.shadowRoot.querySelector(".label");
      if (label) {
        if (isDark) {
          label.classList.add("dark");
        } else {
          label.classList.remove("dark");
        }
      }
    }
  }

  render() {
    this.shadowRoot.innerHTML = `
      <style>
        :host {
          display: flex;
          flex-direction: column;
          align-items: center;
          pointer-events: none; /* Let clicks pass through to map */
        }

        .pin {
          width: 21.6px;
          height: 32.8px;
          pointer-events: all; /* Make the pin clickable */
          cursor: pointer;
        }

        .label {
          position: absolute;
          bottom: -16px;
          left: 50%;
          transform: translateX(-50%);
          background-color: transparent;
          color: black;
          padding: 2px 5px;
          font-size: 10px;
          white-space: nowrap;
          text-shadow: 1px 1px 0.2px white, -1px -1px 0.2px white, 1px -1px 0.2px white, -1px 1px 0.2px white;
        }
        .label.dark {
          color: black;
          text-shadow: 1px 1px 0.2px white, -1px -1px 0.2px white, 1px -1px 0.2px white, -1px 1px 0.2px white;
        }
      </style>
      <svg class="pin" viewBox="0 0 27 41" xmlns="http://www.w3.org/2000/svg">
        <defs>
          <radialGradient id="shadowGradient">
            <stop offset="10%" stop-opacity="0.4"></stop>
            <stop offset="100%" stop-opacity="0.05"></stop>
          </radialGradient>
        </defs>
        <ellipse cx="13.5" cy="34.8" rx="10.5" ry="5.25" fill="url(#shadowGradient)"></ellipse>
        <path fill="${this.color}" d="M27,13.5C27,19.07 20.25,27 14.75,34.5C14.02,35.5 12.98,35.5 12.25,34.5C6.75,27 0,19.22 0,13.5C0,6.04 6.04,0 13.5,0C20.96,0 27,6.04 27,13.5Z"></path>
        <path opacity="0.25" d="M13.5,0C6.04,0 0,6.04 0,13.5C0,19.22 6.75,27 12.25,34.5C13,35.52 14.02,35.5 14.75,34.5C20.25,27 27,19.07 27,13.5C27,6.04 20.96,0 13.5,0ZM13.5,1C20.42,1 26,6.58 26,13.5C26,15.9 24.5,19.18 22.22,22.74C19.95,26.3 16.71,30.14 13.94,33.91C13.74,34.18 13.61,34.32 13.5,34.44C13.39,34.32 13.26,34.18 13.06,33.91C10.28,30.13 7.41,26.31 5.02,22.77C2.62,19.23 1,15.95 1,13.5C1,6.58 6.58,1 13.5,1Z"></path>
        <circle fill="white" cx="13.5" cy="13.5" r="5.5"></circle>
      </svg>
      ${this.label ? `<div class="label">${this.label}</div>` : ""}`;
  }

  static get observedAttributes() {
    return ["color", "label", "coordinates-string", "parser-index"];
  }

  attributeChangedCallback(name, oldValue, newValue) {
    if (oldValue !== newValue) {
      if (name === "coordinates-string") {
        this.coordinatesString = newValue;
      } else if (name === "parser-index") {
        this.parserIndex = newValue;
      } else {
        this[name] = newValue;
        this.render();
        this.updateTheme(document.documentElement.classList.contains("dark"));
      }
    }
  }
}

customElements.define("mapbox-marker", MapboxMarker);
