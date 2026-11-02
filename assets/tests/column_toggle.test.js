/** @jest-environment jsdom */

import { ColumnToggleHelper } from "../js/column_toggle.js";

describe("ColumnToggleHelper", () => {
  beforeEach(() => {
    localStorage.clear();
    document.documentElement.removeAttribute("data-right-column-collapsed");
    document.body.innerHTML = `
      <button id="column-toggle" data-count="3" aria-controls="right-column">
        <span class="close-text">Close log entries</span>
        <span class="toggle-icon"></span>
        <span class="event-count hidden">3 log entries</span>
      </button>
    `;
    window.matchMedia = () => ({ matches: false });
  });

  it("restores the persisted state and keeps the button in sync", () => {
    localStorage.setItem("rightColumnCollapsed", "true");
    ColumnToggleHelper.initializeFromStorage();

    const button = document.getElementById("column-toggle");
    expect(ColumnToggleHelper.isCollapsed()).toBe(true);
    expect(button.getAttribute("aria-expanded")).toBe("false");
    expect(button.querySelector(".event-count").classList.contains("hidden")).toBe(false);

    ColumnToggleHelper.updateColumnState(false);
    expect(localStorage.getItem("rightColumnCollapsed")).toBe("false");
    expect(button.getAttribute("aria-expanded")).toBe("true");
  });

  it("updates mobile labels and count after a LiveView patch", () => {
    window.matchMedia = () => ({ matches: true });
    ColumnToggleHelper.updateColumnState(true);

    const button = document.getElementById("column-toggle");
    expect(button.getAttribute("aria-label")).toBe("Show messages (3)");
    button.dataset.count = "4";
    ColumnToggleHelper.syncButton();
    expect(button.getAttribute("aria-label")).toBe("Show messages (4)");

    ColumnToggleHelper.updateColumnState(false);
    expect(button.getAttribute("aria-label")).toBe("Show case details");
  });
});
