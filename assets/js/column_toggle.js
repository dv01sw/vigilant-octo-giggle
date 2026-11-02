export class ColumnToggleHelper {
  static isCollapsed() {
    return document.documentElement.dataset.rightColumnCollapsed === "true";
  }

  static initializeFromStorage() {
    document.documentElement.dataset.rightColumnCollapsed =
      localStorage.getItem("rightColumnCollapsed") === "true" ? "true" : "false";
    this.syncButton();
  }

  static updateColumnState(collapsed) {
    document.documentElement.dataset.rightColumnCollapsed = String(collapsed);
    localStorage.setItem("rightColumnCollapsed", String(collapsed));
    this.syncButton();
  }

  static syncButton() {
    const button = document.getElementById("column-toggle");
    if (!button) return;

    const collapsed = this.isCollapsed();
    const mobile = window.matchMedia?.("(max-width: 767px)")?.matches ?? false;
    const closeText = button.querySelector(".close-text");
    const countElement = button.querySelector(".event-count");
    const toggleIcon = button.querySelector(".toggle-icon");
    const count = button.dataset.count || "0";

    button.setAttribute("aria-expanded", String(!collapsed));
    button.setAttribute("aria-label", mobile
      ? collapsed ? `Show messages (${count})` : "Show case details"
      : collapsed ? `Show ${count} log entries` : "Close log entries");

    if (closeText) {
      closeText.textContent = mobile ? "Show case details" : "Close log entries";
      closeText.classList.toggle("hidden", collapsed);
    }
    if (countElement) {
      countElement.textContent = mobile ? `Show messages (${count})` : `${count} log entries`;
      countElement.classList.toggle("hidden", !collapsed);
    }
    toggleIcon?.classList.toggle("rotate-180", collapsed);
    toggleIcon?.classList.toggle("hidden", collapsed);
  }
}
