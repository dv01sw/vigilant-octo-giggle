/** @jest-environment jsdom */

import "../js/color_picker.js";

describe("ColorPicker", () => {
  let colorPicker;
  let input;

  beforeEach(() => {
    document.body.innerHTML = `
      <input type="hidden" id="marker-color" value="#FF0000" />
      <color-picker for="marker-color"></color-picker>
    `;
    colorPicker = document.querySelector("color-picker");
    input = document.getElementById("marker-color");
  });

  it("should render color swatches", () => {
    const swatches = colorPicker.querySelectorAll("div");
    expect(swatches.length).toBe(22); // 11 bright + 11 dark
    expect(swatches[0].style.backgroundColor).not.toBe("");
  });

  it("should select the first color by default", () => {
    const firstSwatch = colorPicker.querySelector("div");
    expect(firstSwatch.classList.contains("ring-2")).toBe(true);
    expect(input.value).toBe(firstSwatch.dataset.color);
  });

  it("should change the input value when a color is clicked", () => {
    const thirdSwatch = colorPicker.querySelectorAll("div")[2];
    thirdSwatch.click();

    expect(input.value).toBe(thirdSwatch.dataset.color);
    expect(thirdSwatch.classList.contains("ring-2")).toBe(true);
  });

  it("should only have one selected swatch at a time", () => {
    const firstSwatch = colorPicker.querySelector("div");
    const thirdSwatch = colorPicker.querySelectorAll("div")[2];

    thirdSwatch.click();

    expect(firstSwatch.classList.contains("ring-2")).toBe(false);
    expect(thirdSwatch.classList.contains("ring-2")).toBe(true);
  });

  it("should set color programmatically with setColor", () => {
    const fifthSwatch = colorPicker.querySelectorAll("div")[4];
    const color = fifthSwatch.dataset.color;

    colorPicker.setColor(color);

    expect(input.value).toBe(color);
    expect(fifthSwatch.classList.contains("ring-2")).toBe(true);
  });

  it("should handle setting an unknown color with setColor", () => {
    const unknownColor = "rgb(1, 2, 3)";
    const initialSelected = colorPicker.selectedSwatch;
    expect(initialSelected).not.toBe(null);

    colorPicker.setColor(unknownColor);

    expect(input.value).toBe(unknownColor);
    expect(colorPicker.selectedSwatch).toBe(null);
    expect(initialSelected.classList.contains("ring-2")).toBe(false);
  });

  it("should show an error if 'for' attribute is missing", () => {
    const consoleErrorSpy = jest
      .spyOn(console, "error")
      .mockImplementation(() => {});
    document.body.innerHTML = "<color-picker></color-picker>";

    expect(consoleErrorSpy).toHaveBeenCalledWith(
      "ColorPicker requires a 'for' attribute.",
    );
    consoleErrorSpy.mockRestore();
  });
});
