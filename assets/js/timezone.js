import { settingsProvider, TIME_ZONE } from "./settings_provider";
import { eventBus } from "./event_bus";

export function formatTimestamp(timestamp, timezone) {
  const date = new Date(timestamp * 1000);
  const today = new Date();
  const useUTC = timezone === "utc";

  const getFullYear = useUTC ? date.getUTCFullYear() : date.getFullYear();
  const getMonth = useUTC ? date.getUTCMonth() : date.getMonth();
  const getDate = useUTC ? date.getUTCDate() : date.getDate();
  const getHours = useUTC ? date.getUTCHours() : date.getHours();
  const getMinutes = useUTC ? date.getUTCMinutes() : date.getMinutes();

  const todayGetFullYear = useUTC ? today.getUTCFullYear() : today.getFullYear();
  const todayGetMonth = useUTC ? today.getUTCMonth() : today.getMonth();
  const todayGetDate = useUTC ? today.getUTCDate() : today.getDate();

  const isToday =
    getFullYear === todayGetFullYear &&
    getMonth === todayGetMonth &&
    getDate === todayGetDate;

  const hours = String(getHours).padStart(2, "0");
  const minutes = String(getMinutes).padStart(2, "0");
  const timezoneSuffix = useUTC ? "Z" : "";

  if (isToday) {
    return `Today ${hours}:${minutes}${timezoneSuffix}`;
  }

  const year = getFullYear;
  const month = String(getMonth + 1).padStart(2, "0");
  const day = String(getDate).padStart(2, "0");

  return `${year}-${month}-${day} ${hours}:${minutes}${timezoneSuffix}`;
}

let initialized = false;

export function initializeTimezone() {
  if (initialized) return;
  initialized = true;

  const timezone = settingsProvider.get()[TIME_ZONE] || "utc";
  document.body.dataset.timezone = timezone;

  eventBus.on("settings:updated", (e) => {
    if (e.detail.keys.join(".") === TIME_ZONE) {
      document.body.dataset.timezone = e.detail.value;
      eventBus.dispatch("settings:timezone_changed");
    }
  });
}
