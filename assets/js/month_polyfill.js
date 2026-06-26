const MONTH_NAMES = [
  "January",
  "February",
  "March",
  "April",
  "May",
  "June",
  "July",
  "August",
  "September",
  "October",
  "November",
  "December",
];

const PICKER_ID = "month-polyfill-picker";

let picker = null;
let activeInput = null;
let activeYear = new Date().getFullYear();

const addClasses = (element, classes) => {
  element.classList.add(...classes.trim().split(/\s+/));
};

export const monthInputIsSupported = () => {
  const input = document.createElement("input");
  input.setAttribute("type", "month");
  input.value = "not-a-month";

  return input.type === "month" && input.value !== "not-a-month";
};

const parseMonthValue = (value) => {
  const match = /^(\d{4})-(0[1-9]|1[0-2])$/.exec(value || "");

  if (!match) return null;

  return {
    year: Number(match[1]),
    month: Number(match[2]),
  };
};

const formatMonthValue = (year, month) => {
  return `${year}-${String(month).padStart(2, "0")}`;
};

const yearFromInput = (input) => {
  const parsedValue = parseMonthValue(input.value);
  if (parsedValue) return parsedValue.year;

  const yearMatch = /^(\d{4})/.exec(input.value || "");
  if (yearMatch) return Number(yearMatch[1]);

  const parsedMin = parseMonthValue(input.min);
  if (parsedMin) return parsedMin.year;

  const parsedMax = parseMonthValue(input.max);
  if (parsedMax) return parsedMax.year;

  return new Date().getFullYear();
};

const isMonthDisabled = (input, value) => {
  return (input.min && value < input.min) || (input.max && value > input.max);
};

const dispatchInputEvents = (input) => {
  input.dispatchEvent(new Event("input", { bubbles: true }));
  input.dispatchEvent(new Event("change", { bubbles: true }));
};

const hidePicker = () => {
  if (picker) picker.classList.add("hidden");
  activeInput = null;
};

const positionPicker = () => {
  if (!picker || !activeInput) return;

  picker.classList.remove("hidden");

  const inputRect = activeInput.getBoundingClientRect();
  const pickerRect = picker.getBoundingClientRect();
  const margin = 8;
  const left = Math.min(
    Math.max(margin, inputRect.left),
    window.innerWidth - pickerRect.width - margin,
  );
  let top = inputRect.bottom + 6;

  if (
    top + pickerRect.height > window.innerHeight - margin &&
    inputRect.top - pickerRect.height - 6 > margin
  ) {
    top = inputRect.top - pickerRect.height - 6;
  }

  picker.style.left = `${Math.max(margin, left)}px`;
  picker.style.top = `${Math.max(margin, top)}px`;
};

const renderPicker = () => {
  if (!picker || !activeInput) return;

  const selected = parseMonthValue(activeInput.value);
  const title = picker.querySelector("[data-role='title']");
  const grid = picker.querySelector("[data-role='months']");

  title.textContent = activeYear;
  grid.replaceChildren();

  MONTH_NAMES.forEach((name, index) => {
    const month = index + 1;
    const value = formatMonthValue(activeYear, month);
    const button = document.createElement("button");

    button.type = "button";
    button.dataset.month = String(month);
    button.textContent = name.slice(0, 3);
    button.setAttribute("aria-label", `${name} ${activeYear}`);
    addClasses(button, "btn h-9 min-h-9 rounded-md px-2 text-sm font-medium");

    if (selected && selected.year === activeYear && selected.month === month) {
      addClasses(button, "btn-primary shadow-sm");
    } else {
      addClasses(button, "btn-ghost text-base-content");
    }

    if (isMonthDisabled(activeInput, value)) {
      button.disabled = true;
      addClasses(button, "cursor-not-allowed opacity-35");
    }

    grid.appendChild(button);
  });
};

const showPicker = (input) => {
  if (input.disabled || input.readOnly) return;

  activeInput = input;
  activeYear = yearFromInput(input);
  renderPicker();
  positionPicker();
};

const createPicker = () => {
  const element = document.createElement("div");
  element.id = PICKER_ID;
  element.setAttribute("role", "dialog");
  element.setAttribute("aria-label", "Choose month");
  addClasses(
    element,
    "fixed z-50 hidden w-72 rounded-md border border-base-300 bg-base-100 p-3 text-base-content shadow-xl ring-1 ring-black/5 dark:ring-white/10",
  );

  const header = document.createElement("div");
  addClasses(header, "mb-3 flex items-center justify-between gap-2");

  const previous = document.createElement("button");
  previous.type = "button";
  previous.dataset.action = "previous-year";
  previous.textContent = "<";
  previous.setAttribute("aria-label", "Previous year");
  addClasses(
    previous,
    "btn btn-ghost btn-sm btn-square rounded-md text-base-content/70",
  );

  const title = document.createElement("div");
  title.dataset.role = "title";
  addClasses(title, "text-sm font-semibold tabular-nums");

  const next = document.createElement("button");
  next.type = "button";
  next.dataset.action = "next-year";
  next.textContent = ">";
  next.setAttribute("aria-label", "Next year");
  addClasses(
    next,
    "btn btn-ghost btn-sm btn-square rounded-md text-base-content/70",
  );

  header.append(previous, title, next);

  const months = document.createElement("div");
  months.dataset.role = "months";
  addClasses(months, "grid grid-cols-3 gap-1");

  element.append(header, months);
  document.body.appendChild(element);

  element.addEventListener("mousedown", (event) => {
    event.preventDefault();
  });

  element.addEventListener("click", (event) => {
    const button = event.target.closest("button");
    if (!button || !activeInput) return;

    if (button.dataset.action === "previous-year") {
      activeYear -= 1;
      renderPicker();
      return;
    }

    if (button.dataset.action === "next-year") {
      activeYear += 1;
      renderPicker();
      return;
    }

    if (button.dataset.month) {
      activeInput.value = formatMonthValue(
        activeYear,
        Number(button.dataset.month),
      );
      dispatchInputEvents(activeInput);
      activeInput.focus();
      hidePicker();
    }
  });

  return element;
};

const ensurePicker = () => {
  if (!picker || !picker.isConnected) {
    picker = document.getElementById(PICKER_ID) || createPicker();
  }

  return picker;
};

const upgradeInput = (input) => {
  if (input.dataset.monthPolyfilled === "true") return;

  input.dataset.monthPolyfilled = "true";
  input.placeholder ||= "YYYY-MM";
  input.autocomplete ||= "off";
  input.setAttribute(
    "pattern",
    input.getAttribute("pattern") || "\\d{4}-(0[1-9]|1[0-2])",
  );

  input.addEventListener("focus", () => showPicker(input));
  input.addEventListener("click", () => showPicker(input));
  input.addEventListener("input", () => {
    if (activeInput === input) {
      activeYear = yearFromInput(input);
      renderPicker();
      positionPicker();
    }
  });
};

const monthInputsIn = (root) => {
  const inputs = [];

  if (root instanceof HTMLInputElement && root.matches("input[type='month']")) {
    inputs.push(root);
  }

  if (root.querySelectorAll) {
    inputs.push(...root.querySelectorAll("input[type='month']"));
  }

  return inputs;
};

export const initMonthPolyfill = (root = document, { force = false } = {}) => {
  if (!force && monthInputIsSupported()) return;

  ensurePicker();
  monthInputsIn(root).forEach(upgradeInput);
};

export const observeMonthPolyfills = () => {
  if (monthInputIsSupported()) return null;

  initMonthPolyfill();

  document.addEventListener("mousedown", (event) => {
    if (
      activeInput &&
      event.target !== activeInput &&
      !picker?.contains(event.target)
    ) {
      hidePicker();
    }
  });

  document.addEventListener("keydown", (event) => {
    if (event.key === "Escape") hidePicker();
  });

  window.addEventListener("resize", positionPicker);
  window.addEventListener("scroll", positionPicker, true);

  const observer = new MutationObserver((records) => {
    records.forEach((record) => {
      record.addedNodes.forEach((node) => {
        if (node instanceof Element) initMonthPolyfill(node, { force: true });
      });
    });
  });

  observer.observe(document.body, { childList: true, subtree: true });
  return observer;
};
