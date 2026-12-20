/** @jest-environment jsdom */

import { getPopupContent, popupTemplates } from "../js/popup_templates.js";
import oilAndGasPlatforms from "../map_data/oilAndGasPlatforms.json";

describe("popup templates", () => {
  it("escapes interpolated aircraft fields used by setHTML", () => {
    const html = getPopupContent({
      type: "aircraft",
      name: `<img src=x onerror="alert('xss')">`,
      id: `abc'"><svg/onload=alert(1)>`,
      lat: 35,
      lon: 12,
      timestamp: `123"><img src=x onerror=alert(2)>`,
      speed: `1<script>alert(3)</script>`,
      course: `2" onclick="alert(4)`,
    });

    expect(html).not.toContain("<img");
    expect(html).not.toContain("<script>");
    expect(html).not.toContain(
      '<button class="mt-2 text-blue-500 hover:text-blue-700" onclick=',
    );
    expect(html).toContain(
      "&lt;img src=x onerror=&quot;alert(&#39;xss&#39;)&quot;&gt;",
    );
    expect(html).toContain(
      'data-track-id="abc&#39;&quot;&gt;&lt;svg/onload=alert(1)&gt;"',
    );
  });

  it("escapes imported marker text used in the temporary marker popup", () => {
    const html = popupTemplates.tempMarker({
      label: `<b>Evil</b>`,
      lat: 10,
      lng: 20,
      index: `0" data-pwned="1`,
      coordinatesString: `<script>alert(1)</script>`,
    });

    expect(html).toContain("&lt;b&gt;Evil&lt;/b&gt;");
    expect(html).toContain("&lt;script&gt;alert(1)&lt;/script&gt;");
    expect(html).toContain('data-id="0&quot; data-pwned=&quot;1"');
  });

  it("encodes case links instead of injecting raw ids into href", () => {
    const html = popupTemplates.case({
      id: `foo/bar?x="><script>alert(1)</script>`,
      name: "Case",
      lat: 1,
      lon: 2,
      timestamp: 123,
    });

    expect(html).toContain(
      "/cases/foo%2Fbar%3Fx%3D%22%3E%3Cscript%3Ealert(1)%3C%2Fscript%3E",
    );
    expect(html).not.toContain("<script>");
  });

  it("shows the ship name in ship popups and falls back to the id", () => {
    const namedShipHtml = popupTemplates.ship({
      id: "244870877",
      name: "Sea-Watch 5",
      lat: 1,
      lon: 2,
      timestamp: 123,
    });

    expect(namedShipHtml).toContain("Name: Sea-Watch 5");
    expect(namedShipHtml).not.toContain("Name: 244870877");

    const unnamedShipHtml = popupTemplates.ship({
      id: "244870877",
      lat: 1,
      lon: 2,
      timestamp: 123,
    });

    expect(unnamedShipHtml).toContain("Name: 244870877");
  });

  it("marks inspect track actions as pointer interactions", () => {
    const aircraftHtml = popupTemplates.aircraft({
      id: "AIRCRAFT-123",
      name: "Test Aircraft",
      lat: 1,
      lon: 2,
      timestamp: 123,
    });

    const shipHtml = popupTemplates.ship({
      id: "SHIP-123",
      name: "Test Vessel",
      lat: 1,
      lon: 2,
      timestamp: 123,
    });

    expect(aircraftHtml).toContain(
      'class="btn btn-xs btn-ghost mt-2 cursor-pointer text-blue-500 hover:text-blue-700"',
    );
    expect(shipHtml).toContain(
      'class="btn btn-xs btn-ghost mt-2  text-blue-500 hover:text-blue-700"',
    );
  });

  it("keeps oil and gas description line breaks as escaped plain text", () => {
    const html = popupTemplates.oilAndGas({
      Name: "Rig",
      lat: 33,
      lon: 12,
      description: "- First line\n- <b>Second</b> line",
    });
    const container = document.createElement("div");
    container.innerHTML = html;
    const description = container.querySelector(".whitespace-pre-line");

    expect(description.textContent).toBe("- First line\n- <b>Second</b> line");
    expect(description.querySelector("b, br")).toBeNull();
  });

  it("stores real line breaks in oil and gas descriptions", () => {
    for (const feature of oilAndGasPlatforms.features) {
      expect(feature.properties.description || "").not.toContain("\\n");
    }
  });
});
