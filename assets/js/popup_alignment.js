// Mapbox anchors popups with translate(-50%, -100%) (or -50% vertically for
// side anchors). A popup with an odd or fractional size then lands on a half
// pixel, and Safari draws its text blurred. Rounding the popup up to an even
// pixel width and height keeps those translations on whole pixels.

const evenPixels = (value) => Math.ceil(value / 2) * 2;

export function alignPopupElement(element) {
  if (!element) return;
  element.style.width = "";
  element.style.height = "";
  const { width, height } = element.getBoundingClientRect();
  if (!width || !height) return;
  element.style.width = `${evenPixels(width)}px`;
  element.style.height = `${evenPixels(height)}px`;
}

export function pixelAlignPopup(popup) {
  const align = () => alignPopupElement(popup.getElement?.());
  popup.on?.("open", align);

  // Content updates change the size, so align again after each one.
  ["setHTML", "setText", "setDOMContent"].forEach((method) => {
    const original = popup[method]?.bind(popup);
    if (!original) return;
    popup[method] = (...args) => {
      const result = original(...args);
      align();
      return result;
    };
  });

  return popup;
}
