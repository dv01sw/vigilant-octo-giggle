/**
 * Shared utility for grouping elements by date in a flat container.
 * @param {HTMLElement} containerEl - The container element (e.g., #cases) holding the items to group.
 */
export const groupItems = (containerEl) => {
  if (!containerEl) return;

  // Remove existing headers to prevent duplicates on update
  containerEl.querySelectorAll(".date-header").forEach((el) => el.remove());

  let currentGroup = null;

  // We need to group elements by date
  Array.from(containerEl.children).forEach((child) => {
    // Skip already created headers (though we just cleared them)
    if (child.classList.contains("date-header")) return;

    const date = child.getAttribute("data-date");
    if (!date) return;

    if (date !== currentGroup) {
      currentGroup = date;

      // Create the header
      const header = document.createElement("div");
      header.className = "date-header col-span-full mt-4 mb-2";
      header.innerHTML = `<h2 class="text-lg font-semibold">${date}</h2>`;

      // Insert header before the current child
      containerEl.insertBefore(header, child);
    }
  });

  // Ensure the container is visible after grouping
  containerEl.classList.remove("js-hidden");
};
