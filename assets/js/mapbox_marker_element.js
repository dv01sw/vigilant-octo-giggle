import { escapeHtml } from "./html_safety.js";
import { getThemeIsDark } from "./theme.js";

const DEFAULT_MARKER_COLOR = "#FF0000";

function normalizeColor(value) {
  if (typeof value !== "string") return DEFAULT_MARKER_COLOR;

  const trimmedValue = value.trim();
  if (!trimmedValue) return DEFAULT_MARKER_COLOR;

  if (typeof CSS !== "undefined" && typeof CSS.supports === "function") {
    return CSS.supports("color", trimmedValue)
      ? trimmedValue
      : DEFAULT_MARKER_COLOR;
  }

  return /^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.test(trimmedValue)
    ? trimmedValue
    : DEFAULT_MARKER_COLOR;
}

class MapboxMarker extends HTMLElement {
  constructor() {
    super();
    this.attachShadow({ mode: "open" });
    this.themeChangeHandler = this.handleThemeChange.bind(this);
  }

  connectedCallback() {
    this.color = this.getAttribute("color") || DEFAULT_MARKER_COLOR;
    this.label = this.getAttribute("label") || "";
    this.coordinatesString = this.getAttribute("coordinates-string") || null;
    this.parserIndex = this.getAttribute("parser-index") || "0";

    this.render();
    window.addEventListener("phx:set-theme", this.themeChangeHandler);
    this.updateTheme(getThemeIsDark());
  }

  disconnectedCallback() {
    window.removeEventListener("phx:set-theme", this.themeChangeHandler);
  }

  handleThemeChange(_event) {
    this.updateTheme();
  }
  updateTheme() {
    const isDark = getThemeIsDark();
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
    const safeColor = normalizeColor(this.color);
    const safeLabel = escapeHtml(this.label);

    this.shadowRoot.innerHTML = `
      <style>
        :host {
          display: flex;
          flex-direction: column;
          align-items: center;
          pointer-events: none; /* Let clicks pass through to map */
        }

        /* Whole, even pixel sizes: Mapbox centres the marker with
           translate(-50%, -100%), and Safari blurs half-pixel positions. */
        .pin {
          width: 22px;
          height: 34px;
          pointer-events: all; /* Make the pin clickable */
          cursor: pointer;
        }

        .label {
          position: absolute;
          top: calc(100% - 6px);
          /* Centred by layout, not a translate. */
          left: -150px;
          right: -150px;
          text-align: center;
          background-color: transparent;
          color: black;
          padding: 2px 5px;
          /* Font and line height are explicit so Safari and Firefox match.
             Safari's "Never use font sizes smaller than" setting can still
             enlarge it. */
          font: 500 11px/1.2 "Helvetica Neue", Arial, Helvetica, sans-serif;
          text-transform: uppercase;
          letter-spacing: 0.04em;
          white-space: nowrap;
          /* A crisp 1px halo, the same on every side: unblurred shadows in all
             eight directions (four diagonal ones alone look lopsided in Safari). */
          text-shadow:
            -1px -1px 0 white, 0 -1px 0 white, 1px -1px 0 white,
            -1px 0 0 white, 1px 0 0 white,
            -1px 1px 0 white, 0 1px 0 white, 1px 1px 0 white;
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
        <path class="pin-fill" d="M27,13.5C27,19.07 20.25,27 14.75,34.5C14.02,35.5 12.98,35.5 12.25,34.5C6.75,27 0,19.22 0,13.5C0,6.04 6.04,0 13.5,0C20.96,0 27,6.04 27,13.5Z"></path>
        <path opacity="0.25" d="M13.5,0C6.04,0 0,6.04 0,13.5C0,19.22 6.75,27 12.25,34.5C13,35.52 14.02,35.5 14.75,34.5C20.25,27 27,19.07 27,13.5C27,6.04 20.96,0 13.5,0ZM13.5,1C20.42,1 26,6.58 26,13.5C26,15.9 24.5,19.18 22.22,22.74C19.95,26.3 16.71,30.14 13.94,33.91C13.74,34.18 13.61,34.32 13.5,34.44C13.39,34.32 13.26,34.18 13.06,33.91C10.28,30.13 7.41,26.31 5.02,22.77C2.62,19.23 1,15.95 1,13.5C1,6.58 6.58,1 13.5,1Z"></path>
        <circle fill="white" cx="13.5" cy="13.5" r="5.5"></circle>
      </svg>
      ${safeLabel ? `<div class="label">${safeLabel}</div>` : ""}`;
    this.shadowRoot.querySelector(".pin-fill").setAttribute("fill", safeColor);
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
        this.updateTheme(getThemeIsDark());
      }
    }
  }
}

customElements.define("mapbox-marker", MapboxMarker);
