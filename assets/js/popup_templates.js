import { formatLatLonDMS } from "./geospatial_calculations.js";
import { escapeHtml } from "./html_safety.js";
import { settingsProvider, TIME_ZONE } from "./settings_provider.js";
import { formatTimestamp } from "./timezone.js";

function getFormattedTimestamp(timestamp) {
  const timezone = settingsProvider.get()[TIME_ZONE];
  return formatTimestamp(timestamp, timezone);
}

export const popupTemplates = {
  aircraft: (props) => `
    <div>
      <h3 class="font-bold">Aircraft</h3>
      <p>Name: ${escapeHtml(props.name)}</p>
      <p>ICAO: ${escapeHtml(props.id)}</p>
      <p>Last position: ${formatLatLonDMS(props.lat, props.lon)}</p>
      <p>Last seen: <span data-timestamp="${escapeHtml(
        props.timestamp,
      )}">${getFormattedTimestamp(props.timestamp)}</span></p>
      ${
        props.speed !== null && props.speed !== undefined
          ? `<p>Speed: ${escapeHtml(props.speed)} kts</p>`
          : ""
      }
      ${
        props.course !== null && props.course !== undefined
          ? `<p>Course: ${escapeHtml(props.course)}°</p>`
          : ""
      }
      <button
        class="btn btn-xs btn-ghost mt-2 cursor-pointer text-blue-500 hover:text-blue-700"
        data-action="track:inspect"
        data-track-id="${escapeHtml(props.id)}"
      >
        Inspect Track
      </button>
    </div>
  `,
  ship: (props) => `
    <div>
      <h3 class="font-bold">Ship</h3>
      <p>Name: ${escapeHtml(props.name || props.id)}</p>
      <p>Last seen: <span data-timestamp="${escapeHtml(
        props.timestamp,
      )}">${getFormattedTimestamp(props.timestamp)}</span></p>
      <p>Last position: ${formatLatLonDMS(props.lat, props.lon)}</p>
      ${
        props.speed !== null && props.speed !== undefined
          ? `<p>Speed: ${escapeHtml(props.speed)} kts</p>`
          : ""
      }
      ${
        props.course !== null && props.course !== undefined
          ? `<p>Course: ${escapeHtml(props.course)}°</p>`
          : ""
      }
      <button
        class="btn btn-xs btn-ghost mt-2  text-blue-500 hover:text-blue-700"
        data-action="track:inspect"
        data-track-id="${escapeHtml(props.id)}"
      >
        Inspect Track
      </button>
    </div>
  `,
  case: (props) => `
    <div>
      <h3 class="font-bold">Case</h3>
      <p>Name: ${escapeHtml(props.name)}</p>
      <p><a href="/cases/${encodeURIComponent(
        props.id,
      )}" class="text-blue-500 hover:text-blue-700">View Details</a></p>
      <p>Last position: ${formatLatLonDMS(props.lat, props.lon)}</p>
      <p>Last seen: <span data-timestamp="${escapeHtml(
        props.timestamp,
      )}">${getFormattedTimestamp(props.timestamp)}</span></p>
    </div>
  `,
  tempMarker: (props) => `
    <div>
      <h3 class="font-bold">${escapeHtml(props.label || "Marker")}</h3>
      <p>Position: ${formatLatLonDMS(props.lat, props.lng)}</p>
      ${
        props.coordinatesString
          ? `<p>Received text: ${escapeHtml(props.coordinatesString)}</p>`
          : ""
      }
      <div class="flex justify-between items-center mt-2">
        <button class="btn btn-xs btn-ghost text-blue-500 hover:text-blue-700" data-action="marker:edit" data-id="${escapeHtml(
          props.index,
        )}">
          Edit
        </button>
        <button class="btn btn-xs btn-ghost text-red-500 hover:text-red-700" data-action="marker:remove" data-id="${escapeHtml(
          props.index,
        )}">
          Remove
        </button>
      </div>
    </div>
  `,
  oilAndGas: (props) => `
    <div>
      <h3 class="font-bold">${escapeHtml(props.Name)} (Oil/Gas)</h3>

      <p><b>Position: </b>${formatLatLonDMS(props.lat, props.lon)}</p>
      ${
        props.description
          ? `<p><b>Description:</b></p><p class="whitespace-pre-line">${escapeHtml(props.description)}</p>`
          : ""
      }
    </div>
  `,
};

export function getPopupContent(properties) {
  const template = popupTemplates[properties.type] || popupTemplates.oilAndGas;
  return template(properties);
}
