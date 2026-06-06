/** @jest-environment jsdom */

jest.mock("../js/theme.js", () => ({
  getThemeIsDark: jest.fn(() => false),
}));

import "../js/mapbox_marker_element.js";

describe("MapboxMarker", () => {
  const originalCSS = globalThis.CSS;

  beforeEach(() => {
    document.body.innerHTML = "";
    globalThis.CSS = {
      supports: jest.fn((property, value) => {
        if (property !== "color") return false;
        return value === "#00FF00" || value === "oklch(80% 0.23 0)";
      }),
    };
  });

  afterEach(() => {
    document.body.innerHTML = "";
    globalThis.CSS = originalCSS;
  });

  it("escapes marker labels before rendering them into the shadow DOM", () => {
    const marker = document.createElement("mapbox-marker");
    marker.setAttribute("label", '<img src=x onerror="alert(1)">');

    document.body.appendChild(marker);

    const label = marker.shadowRoot.querySelector(".label");
    expect(label).not.toBeNull();
    expect(label.textContent).toBe('<img src=x onerror="alert(1)">');
    expect(marker.shadowRoot.querySelector("img")).toBeNull();
  });

  it("falls back to the default color when the marker color is invalid", () => {
    const marker = document.createElement("mapbox-marker");
    marker.setAttribute("color", 'red" /><script>alert(1)</script>');

    document.body.appendChild(marker);

    const pinPath = marker.shadowRoot.querySelector("svg path");
    expect(pinPath.getAttribute("fill")).toBe("#FF0000");
    expect(marker.shadowRoot.querySelector("script")).toBeNull();
  });

  it("preserves valid CSS colors", () => {
    const marker = document.createElement("mapbox-marker");
    marker.setAttribute("color", "oklch(80% 0.23 0)");

    document.body.appendChild(marker);

    const pinPath = marker.shadowRoot.querySelector("svg path");
    expect(pinPath.getAttribute("fill")).toBe("oklch(80% 0.23 0)");
  });
});
