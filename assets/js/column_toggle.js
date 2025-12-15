export class ColumnToggleHelper {
  static updateColumnState(collapsed) {
    const leftColumn = document.getElementById("left-column");
    const rightColumn = document.getElementById("right-column");
    const toggleIcon = document.querySelector("#column-toggle .toggle-icon");
    const toggleButton = document.getElementById("column-toggle");
    const leftColumnContent = leftColumn?.querySelector(".left-column-content");
    const countElement = toggleButton?.querySelector(".event-count");
    const closeText = toggleButton?.querySelector(".close-text");

    localStorage.setItem("rightColumnCollapsed", collapsed);

    if (collapsed) {
      leftColumn?.classList.remove("w-1/2");
      leftColumn?.classList.add("w-full");
      rightColumn?.classList.add("hidden");
      toggleIcon?.classList.add("rotate-180", "hidden");
      closeText?.classList.add("hidden");
      countElement?.classList.remove("hidden");
      leftColumnContent?.classList.add("md:columns-2", "gap-8");
    } else {
      leftColumn?.classList.remove("w-full");
      leftColumn?.classList.add("w-1/2");
      rightColumn?.classList.remove("hidden");
      toggleIcon?.classList.remove("rotate-180", "hidden");
      closeText?.classList.remove("hidden");
      countElement?.classList.add("hidden");
      leftColumnContent?.classList.remove("md:columns-2", "gap-8");
    }
  }

  static initializeFromStorage() {
    const isCollapsed = localStorage.getItem("rightColumnCollapsed") === "true";
    this.updateColumnState(isCollapsed);
    return isCollapsed;
  }
}
