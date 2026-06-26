/** @jest-environment jsdom */

import { initMonthPolyfill } from "../js/month_polyfill.js";

describe("month polyfill", () => {
  beforeEach(() => {
    document.body.innerHTML = "";
  });

  test("sets YYYY-MM on the original input and dispatches form events", () => {
    document.body.innerHTML = `
      <form>
        <input id="report-month" type="month" value="2024-03" />
      </form>
    `;

    const input = document.getElementById("report-month");
    const inputListener = jest.fn();
    const changeListener = jest.fn();

    input.addEventListener("input", inputListener);
    input.addEventListener("change", changeListener);

    initMonthPolyfill(document, { force: true });
    input.focus();

    document
      .querySelector("#month-polyfill-picker button[data-month='5']")
      .click();

    expect(input.value).toBe("2024-05");
    expect(inputListener).toHaveBeenCalledTimes(1);
    expect(changeListener).toHaveBeenCalledTimes(1);
    expect(input.dataset.monthPolyfilled).toBe("true");
  });

  test("disables months outside min and max bounds", () => {
    document.body.innerHTML = `
      <input id="bounded-month" type="month" min="2024-04" max="2024-06" value="2024-05" />
    `;

    const input = document.getElementById("bounded-month");

    initMonthPolyfill(document, { force: true });
    input.focus();

    expect(
      document.querySelector("#month-polyfill-picker button[data-month='3']")
        .disabled,
    ).toBe(true);
    expect(
      document.querySelector("#month-polyfill-picker button[data-month='4']")
        .disabled,
    ).toBe(false);
    expect(
      document.querySelector("#month-polyfill-picker button[data-month='7']")
        .disabled,
    ).toBe(true);
  });

  test("uses primary styling for the selected month", () => {
    document.body.innerHTML = `
      <input id="styled-month" type="month" value="2024-05" />
    `;

    const input = document.getElementById("styled-month");

    initMonthPolyfill(document, { force: true });
    input.focus();

    const selectedMonth = document.querySelector(
      "#month-polyfill-picker button[data-month='5']",
    );
    const unselectedMonth = document.querySelector(
      "#month-polyfill-picker button[data-month='6']",
    );

    expect(selectedMonth.classList.contains("btn-primary")).toBe(true);
    expect(selectedMonth.classList.contains("btn-ghost")).toBe(false);
    expect(unselectedMonth.classList.contains("btn-ghost")).toBe(true);
  });
});
