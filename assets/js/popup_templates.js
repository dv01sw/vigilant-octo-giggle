import { formatLatLonDMS } from "./geospatial_calculations.js";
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
      <p>Name: ${props.name}</p>
      <p>ICAO: ${props.id}</p>
      <p>Last position: ${formatLatLonDMS(props.lat, props.lon)}</p>
      <p>Last seen: <span data-timestamp="${
        props.timestamp
      }">${getFormattedTimestamp(props.timestamp)}</span></p>
      ${
        props.speed !== null && props.speed !== undefined
          ? `<p>Speed: ${props.speed} kts</p>`
          : ""
      }
      ${
        props.course !== null && props.course !== undefined
          ? `<p>Course: ${props.course}°</p>`
          : ""
      }
      <button class="mt-2 text-blue-500 hover:text-blue-700"
              onclick="eventBus.dispatch('track:inspect', { id: '${props.id}' }); document.querySelector('.mapboxgl-popup').remove()">
        Inspect Track
      </button>
    </div>
  `,
  ship: (props) => `
    <div>
      <h3 class="font-bold">Ship</h3>
      <p>Name: ${props.id}</p>
      <p>Last seen: <span data-timestamp="${
        props.timestamp
      }">${getFormattedTimestamp(props.timestamp)}</span></p>
      <p>Last position: ${formatLatLonDMS(props.lat, props.lon)}</p>
      ${
        props.speed !== null && props.speed !== undefined
          ? `<p>Speed: ${props.speed} kts</p>`
          : ""
      }
      ${
        props.course !== null && props.course !== undefined
          ? `<p>Course: ${props.course}°</p>`
          : ""
      }
      <button class="mt-2 text-blue-500 hover:text-blue-700"
              onclick="eventBus.dispatch('track:inspect', { id: '${props.id}' }); document.querySelector('.mapboxgl-popup').remove()">
        Inspect Track
      </button>
    </div>
  `,
  case: (props) => `
    <div>
      <h3 class="font-bold">Case</h3>
      <p>Name: ${props.name}</p>
      <p><a href="/cases/${
        props.id
      }" class="text-blue-500 hover:text-blue-700">View Details</a></p>
      <p>Last position: ${formatLatLonDMS(props.lat, props.lon)}</p>
      <p>Last seen: <span data-timestamp="${
        props.timestamp
      }">${getFormattedTimestamp(props.timestamp)}</span></p>
    </div>
  `,
  tempMarker: (props) => `
    <div>
      <h3 class="font-bold">${props.label || "Marker"}</div>
      <p>Position: ${formatLatLonDMS(props.lat, props.lng)}</p>
      ${props.coordinatesString ? `<p>Received text: ${props.coordinatesString}</p>` : ""}
      <div class="flex justify-between items-center mt-2">
        <button class="text-blue-500 hover:text-blue-700" onclick="eventBus.dispatch('marker:edit', { index: ${
          props.index
        } }); document.querySelector('.mapboxgl-popup').remove()">
          Edit
        </button>
        <button class="text-red-500 hover:text-red-700" onclick="eventBus.dispatch('marker:remove', { index: ${
          props.index
        } })">
          Remove
        </button>
      </div>
    </div>
  `,
  oilAndGas: (props) => `
    <div>
      <h3 class="font-bold">${props.Name} (Oil/Gas)</h3>

      <p><b>Position: </b>${formatLatLonDMS(props.lat, props.lon)}</p>
      ${
        props.description
          ? `<p><b>Description:</b><br> ${props.description.replace(
              /\\n/g,
              "<br>",
            )}</p>`
          : ""
      }
    </div>
  `,
};

export function getPopupContent(properties) {
  const template = popupTemplates[properties.type] || popupTemplates.oilAndGas;
  return template(properties);
}
