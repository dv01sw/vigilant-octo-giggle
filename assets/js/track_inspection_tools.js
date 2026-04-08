import mapboxgl from "mapbox-gl";
import { formatLatLonDMS } from "./geospatial_calculations";
import { eventBus } from "./event_bus.js";
import { settingsProvider, TIME_ZONE } from "./settings_provider.js";
import { formatTimestamp } from "./timezone.js";

// Utility to calculate the closest point on a line segment
function closestPointOnSegment(p, v, w) {
  // p, v, w are [lng, lat]
  const l2 = (v[0] - w[0]) ** 2 + (v[1] - w[1]) ** 2;
  if (l2 === 0) return v;
  let t = ((p[0] - v[0]) * (w[0] - v[0]) + (p[1] - v[1]) * (w[1] - v[1])) / l2;
  t = Math.max(0, Math.min(1, t));
  return [v[0] + t * (w[0] - v[0]), v[1] + t * (w[1] - v[1])];
}

export class TrackInspection {
  constructor(map, positionData) {
    this.map = map;
    this.positionData = positionData;
    this.active = false;
    this.lineId = "inspection-line";
    this.pointId = "inspection-point";
    this.popup = new mapboxgl.Popup({ closeButton: false });
    this.mouseMoveHandler = this.onMouseMove.bind(this);
    this.keyHandler = this.onKeyDown.bind(this);

    this.onTrackInspect = (e) => {
      this.start(this.positionData.tracks[e.detail.id]);
    };
    eventBus.on("track:inspect", this.onTrackInspect);
  }

  destroy() {
    this.reset();
    eventBus.off("track:inspect", this.onTrackInspect);
  }

  start(track) {
    if (!track) {
      console.warn("Track param mandatory");
      return;
    }
    console.log("Starting track inspection for:", track.id);
    if (this.active) this.reset();
    this.track = track;
    this.positions = track.positions;
    // add line source & layer
    this.map.addSource(this.lineId, {
      type: "geojson",
      data: {
        type: "Feature",
        geometry: {
          type: "LineString",
          coordinates: this.positions.map((p) => [p[2], p[1]]),
        },
      },
    });
    this.map.addLayer({
      id: this.lineId,
      type: "line",
      source: this.lineId,
      paint: {
        "line-color": "#ff0000",
        "line-width": 2,
        "line-emissive-strength": 0.95,
      },
    });
    // add point source & layer
    this.map.addSource(this.pointId, {
      type: "geojson",
      data: { type: "FeatureCollection", features: [] },
    });
    this.map.addLayer({
      id: this.pointId,
      type: "circle",
      source: this.pointId,
      paint: {
        "circle-radius": 5,
        "circle-color": "#ffffff",
        "circle-stroke-color": "#000000",
        "circle-stroke-width": 1,
        "circle-emissive-strength": 0.95,
      },
    });
    this.map.on("mousemove", this.mouseMoveHandler);
    window.addEventListener("keydown", this.keyHandler);
    this.active = true;
    eventBus.dispatch("notification:show", {
      id: "track-inspection-notification",
      message: "Track inspection active. Press <kbd class='kbd -mx-2 text-black dark:text-white'>ESC</kbd> to exit.",
      sticky: true,
      type: "info"
    });
  }

  onMouseMove(e) {
    const mouse = [e.lngLat.lng, e.lngLat.lat];
    let best = { dist: Infinity, coord: null, idx: 0 };
    // find closest point
    for (let i = 0; i < this.positions.length - 1; i++) {
      const v = [this.positions[i][2], this.positions[i][1]];
      const w = [this.positions[i + 1][2], this.positions[i + 1][1]];
      const proj = closestPointOnSegment(mouse, v, w);
      const d2 = (mouse[0] - proj[0]) ** 2 + (mouse[1] - proj[1]) ** 2;
      if (d2 < best.dist) {
        best = { dist: d2, coord: proj, idx: i };
      }
    }
    // update point
    this.map.getSource(this.pointId).setData({
      type: "FeatureCollection",
      features: [
        {
          type: "Feature",
          geometry: { type: "Point", coordinates: best.coord },
        },
      ],
    });
    // update popup
    const [lng, lat] = best.coord;
    const [timestamp] = this.positions[best.idx];
    console.log(`Closest point found:`, {
      lng,
      lat,
      timestamp,
      segmentIndex: best.idx,
    });
    this.popup
      .setLngLat(best.coord)
      .setOffset([0, -10])
      .setHTML(
        `<div>
           <p><b>${this.track.name || this.track.id}</b></p>
           <p>${formatTimestamp(
             timestamp,
             settingsProvider.get()[TIME_ZONE],
           )}</p>
           <p>${formatLatLonDMS(lat, lng)}</p>
         </div>`,
      )
      .addClassName("dark:text-black")
      .addTo(this.map);
  }

  onKeyDown(e) {
    if (e.key === "Escape") {
      this.reset();
    }
  }

  reset() {
    if (!this.active) return;
    console.log("Resetting track inspection.");
    if (this.map.getLayer(this.pointId)) {
      this.map.removeLayer(this.pointId);
      this.map.removeSource(this.pointId);
    }
    if (this.map.getLayer(this.lineId)) {
      this.map.removeLayer(this.lineId);
      this.map.removeSource(this.lineId);
    }
    this.popup.remove();
    this.map.off("mousemove", this.mouseMoveHandler);
    window.removeEventListener("keydown", this.keyHandler);
    this.active = false;
    eventBus.dispatch("notification:hide", {
      id: "track-inspection-notification",
    });
  }
}
