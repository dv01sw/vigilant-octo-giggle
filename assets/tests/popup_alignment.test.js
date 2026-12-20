/** @jest-environment jsdom */

import { alignPopupElement, pixelAlignPopup } from "../js/popup_alignment.js";

function elementOfSize(width, height) {
  const element = document.createElement("div");
  element.getBoundingClientRect = () => ({ width, height });
  return element;
}

test("rounds a popup up to an even pixel width and height", () => {
  const element = elementOfSize(181.4, 87);
  alignPopupElement(element);
  expect(element.style.width).toBe("182px");
  expect(element.style.height).toBe("88px");
});

test("leaves hidden popups alone", () => {
  const element = elementOfSize(0, 0);
  alignPopupElement(element);
  expect(element.style.width).toBe("");
});

test("aligns again on open and after each content update", () => {
  const element = elementOfSize(101, 41);
  const handlers = {};
  const popup = {
    getElement: () => element,
    on: (name, handler) => { handlers[name] = handler; },
    setHTML: jest.fn(function () { return this; }),
  };

  expect(pixelAlignPopup(popup)).toBe(popup);
  handlers.open();
  expect(element.style.width).toBe("102px");

  element.getBoundingClientRect = () => ({ width: 120.5, height: 60 });
  expect(popup.setHTML("<b>new</b>")).toBe(popup);
  expect(element.style.width).toBe("122px");
  expect(element.style.height).toBe("60px");
});
