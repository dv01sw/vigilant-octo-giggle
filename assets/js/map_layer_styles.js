import { settingsProvider } from "./settings_provider.js";

const defaultEmissiveStrength = 0.95;

const lightColors = {
  aircraftsStateTrack: "#1307b5",
  aircraftsStateTrackpoints: "#1307b5",
  aircraftsOtherTrack: "#6b7280",
  shipsOther: "#f2f7b2",
  aircraftsNgoTrack: "#f55f14",
  aircraftsNgoTrackpoints: "#ff4000",
  shipsNgo: "#ffee03",
  sarZone: "#8a1d41",
  territorialWaters: "#0022ee",
  tunisiaMilArea: "#fc8c03",
  caseTrack: "#d900ff",
  casePoint: "#d900ff",
  casePointOld: "#a67fad",
  casePointOrbit: "#ffda00",
  fplTrack: "#ff69b4",
};

const darkColors = {
  aircraftsStateTrack: "#473af8",
  aircraftsStateTrackpoints: "#a59ef7",
  aircraftsNgoTrack: "#f55f14",
  aircraftsNgoTrackpoints: "#ff4000",
  aircraftsOtherTrack: "#a0a0a0",
  shipsOther: "#f2f7b2",
  shipsNgo: "#ffff66",
  sarZone: "#ff4d88",
  territorialWaters: "#668cff",
  tunisiaMilArea: "#ffd480",
  caseTrack: "#e680ff",
  casePoint: "#e680ff",
  casePointOld: "#c2a2d9",
  casePointOrbit: "#ffda00",
  fplTrack: "#ff69b4",
};

export const getMeasurementStyles = (isDark) => ({
  point: {
    "circle-radius": 6,
    "circle-color": isDark ? "#8f95ff" : "#071275",
    "circle-stroke-width": 2,
    "circle-stroke-color": "#FFFFFF",
    "circle-emissive-strength": defaultEmissiveStrength,
  },
  line: {
    "line-color": isDark ? "#8f95ff" : "#071275",
    "line-width": 1.5,
    "line-opacity": isDark ? 0.9 : 0.7,
    "line-emissive-strength": defaultEmissiveStrength,
  },
  text: {
    "text-color": isDark ? "#FFFFFF" : "#000000",
    "text-halo-color": isDark ? "#000000" : "#FFFFFF",
    "text-halo-width": 2,
  },
});

export const getStatisticsLayerStyles = (isDark) => ({
  caseRouteDensityLayer: {
    id: "case-route-density-heatmap",
    type: "heatmap",
    source: "case-route-density",
    paint: {
      "heatmap-weight": ["get", "density_weight"],
      "heatmap-intensity": [
        "interpolate",
        ["linear"],
        ["zoom"],
        4,
        0.8,
        10,
        2.4,
      ],
      "heatmap-radius": ["interpolate", ["linear"], ["zoom"], 4, 12, 10, 34],
      "heatmap-color": [
        "interpolate",
        ["linear"],
        ["heatmap-density"],
        0,
        "rgba(255, 237, 213, 0)",
        0.2,
        "rgba(254, 215, 170, 0.55)",
        0.45,
        "rgba(251, 146, 60, 0.72)",
        0.7,
        "rgba(234, 88, 12, 0.82)",
        1,
        "rgba(154, 52, 18, 0.92)",
      ],
      "heatmap-opacity": isDark ? 0.82 : 0.74,
    },
  },
  departureCountLayers: [
    {
      id: "departure-count-circles",
      type: "circle",
      source: "departure-counts",
      paint: {
        "circle-radius": [
          "interpolate",
          ["linear"],
          ["get", "relative_size"],
          0,
          6,
          1,
          30,
        ],
        "circle-color": isDark ? "#2dd4bf" : "#0f766e",
        "circle-opacity": 0.78,
        "circle-stroke-color": isDark ? "#f8fafc" : "#ffffff",
        "circle-stroke-width": 1.5,
      },
    },
    {
      id: "departure-count-labels",
      type: "symbol",
      source: "departure-counts",
      layout: {
        "text-field": ["to-string", ["get", "departure_count"]],
        "text-font": ["Open Sans Bold"],
        "text-size": 11,
        "text-allow-overlap": true,
        "text-ignore-placement": true,
      },
      paint: {
        "text-color": isDark ? "#042f2e" : "#ffffff",
        "text-halo-color": isDark ? "#99f6e4" : "#134e4a",
        "text-halo-width": 0.5,
      },
    },
  ],
});

export const getLayerStyles = (isDark) => {
  const colors = isDark ? darkColors : lightColors;
  const textColor = isDark ? "#ffffff" : "#000000";
  const textHaloColor = isDark ? "#000000" : "#ffffff";
  const textHaloWidth = 1;
  // Aircraft and ship names sit on busy map areas; a wider halo keeps them readable.
  const actorTextHaloWidth = 1.5;
  const actorTextSize = 11;
  const actorTextFont = ["Open Sans Semibold"];
  const textRadialOffset = 1.4;

  const vis = settingsProvider.get().visibility;
  const visibility = (isVisible) => (isVisible ? "visible" : "none");

  // Aircraft are grouped as NGO, State/FRONTEX, and Other.
  const ngoAircraftPosVisibility = visibility(vis.aircrafts.ngo.point);
  const ngoAircraftTrackVisibility = visibility(vis.aircrafts.ngo.track);
  const stateAircraftPosVisibility = visibility(vis.aircrafts.state.point);
  const stateAircraftTrackVisibility = visibility(vis.aircrafts.state.track);
  const otherAircraftPosVisibility = visibility(vis.aircrafts.other.point);
  const otherAircraftTrackVisibility = visibility(vis.aircrafts.other.track);

  // Fav ships are considered NGO ships, others are 'other'.
  const favShipPosVisibility = visibility(vis.ships.ngo.point);
  const favShipTrackVisibility = visibility(vis.ships.ngo.track);
  const shipPosVisibility = visibility(vis.ships.other.point);
  const shipTrackVisibility = visibility(vis.ships.other.track);

  const variableAnchors = [
    "top",
    "bottom",
    "left",
    "right",
    "top-left",
    "top-right",
    "bottom-left",
    "bottom-right",
  ];

  return {
    backgroundLayers: [
      {
        id: "oilAndGasPlatforms",
        type: "symbol",
        source: "oilAndGasPlatforms",
        layout: {
          "icon-image": "tower-fire",
          "icon-size": 0.6,
          "icon-allow-overlap": true,
        },
        visibilityKey: "oilAndGasPlatforms",
      },
      {
        id: "sarZone",
        type: "line",
        source: "sarZone",
        paint: {
          "line-color": colors.sarZone,
          "line-width": 1.1,
          "line-opacity": isDark ? 0.6 : 0.7,
          "line-emissive-strength": defaultEmissiveStrength,
        },
        visibilityKey: "sarAndMilitary",
      },
      {
        id: "territorialWaters",
        type: "line",
        source: "territorialWaters",
        paint: {
          "line-color": colors.territorialWaters,
          "line-width": 1,
          "line-opacity": isDark ? 0.6 : 0.7,
          "line-emissive-strength": defaultEmissiveStrength,
        },
        visibilityKey: "territorialWaters",
      },
      {
        id: "tunisiaMilArea",
        type: "fill",
        source: "tunisiaMilArea",
        paint: {
          "fill-color": colors.tunisiaMilArea,
          "fill-opacity": 0.3,
          "fill-emissive-strength": 0.5,
        },
        visibilityKey: "sarAndMilitary",
        pattern: true,
      },
    ],
    vesselLayers: [
      {
        id: "ships.other.track",
        type: "line",
        source: "all-tracks",
        filter: [
          "all",
          ["==", ["get", "type"], "ship"],
          ["!=", ["get", "favourite"], true],
        ],
        layout: { visibility: shipTrackVisibility },
        paint: {
          "line-color": colors.shipsOther,
          "line-width": 2,
          "line-opacity": isDark ? 0.1 : 0.2,
          "line-emissive-strength": defaultEmissiveStrength,
        },
      },
      {
        id: "ships.other.point",
        type: "symbol",
        source: "positions",
        filter: [
          "all",
          ["==", ["get", "type"], "ship"],
          ["!=", ["get", "favourite"], true],
        ],
        minzoom: 0,
        layout: {
          "icon-image": "triangle_light",
          "icon-size": 0.4,
          "icon-rotate": ["get", "course"],
          visibility: shipPosVisibility,
        },
        paint: {
          "icon-color": colors.shipsOther,
          "icon-opacity": isDark ? 0.3 : 0.4,
        },
      },
      {
        id: "ships.ngo.track",
        type: "line",
        source: "all-tracks",
        filter: [
          "all",
          ["==", ["get", "type"], "ship"],
          ["==", ["get", "favourite"], true],
        ],
        layout: { visibility: favShipTrackVisibility },
        paint: {
          "line-color": colors.shipsNgo,
          "line-width": 2,
          "line-opacity": 0.9,
          "line-emissive-strength": defaultEmissiveStrength,
        },
      },
      {
        id: "aircrafts.state.track",
        type: "line",
        source: "all-tracks",
        filter: [
          "all",
          ["==", ["get", "type"], "aircraft"],
          ["in", ["get", "actor"], ["literal", ["state", "frontex"]]],
        ],
        layout: { visibility: stateAircraftTrackVisibility },
        paint: {
          "line-color": colors.aircraftsStateTrack,
          "line-width": 1.5,
          "line-opacity": 0.8,
          "line-emissive-strength": defaultEmissiveStrength,
        },
      },
      {
        id: "aircrafts.state.trackpoints",
        type: "circle",
        source: "all-tracks",
        filter: [
          "all",
          ["==", ["get", "type"], "aircraft"],
          ["in", ["get", "actor"], ["literal", ["state", "frontex"]]],
        ],
        minzoom: 8,
        layout: { visibility: stateAircraftTrackVisibility },
        paint: {
          "circle-radius": ["interpolate", ["linear"], ["zoom"], 8, 2, 12, 4],
          "circle-color": colors.aircraftsStateTrackpoints,
          "circle-opacity": isDark ? 0.5 : 0.4,
          "circle-emissive-strength": defaultEmissiveStrength,
        },
      },
      {
        id: "aircrafts.other.track",
        type: "line",
        source: "all-tracks",
        filter: [
          "all",
          ["==", ["get", "type"], "aircraft"],
          [
            "!",
            ["in", ["get", "actor"], ["literal", ["ngo", "state", "frontex"]]],
          ],
        ],
        layout: { visibility: otherAircraftTrackVisibility },
        paint: {
          "line-color": colors.aircraftsOtherTrack,
          "line-width": 1.2,
          "line-opacity": isDark ? 0.3 : 0.35,
          "line-emissive-strength": defaultEmissiveStrength,
        },
      },
      {
        id: "aircrafts.ngo.track",
        type: "line",
        source: "all-tracks",
        filter: [
          "all",
          ["==", ["get", "type"], "aircraft"],
          ["==", ["get", "actor"], "ngo"],
        ],
        layout: { visibility: ngoAircraftTrackVisibility },
        paint: {
          "line-color": colors.aircraftsNgoTrack,
          "line-width": 2,
          "line-opacity": 0.9,
          "line-emissive-strength": defaultEmissiveStrength,
        },
      },
      {
        id: "aircrafts.ngo.trackpoints",
        type: "circle",
        source: "all-tracks",
        filter: [
          "all",
          ["==", ["get", "type"], "aircraft"],
          ["==", ["get", "actor"], "ngo"],
        ],
        minzoom: 8,
        layout: { visibility: ngoAircraftTrackVisibility },
        paint: {
          "circle-radius": ["interpolate", ["linear"], ["zoom"], 8, 2, 12, 4],
          "circle-color": colors.aircraftsNgoTrackpoints,
          "circle-opacity": 1,
          "circle-emissive-strength": defaultEmissiveStrength,
        },
      },
      {
        id: "aircrafts.state.point",
        type: "symbol",
        source: "positions",
        filter: [
          "all",
          ["==", ["get", "type"], "aircraft"],
          ["in", ["get", "actor"], ["literal", ["state", "frontex"]]],
        ],
        minzoom: 0,
        layout: {
          "icon-image": "airplane_blue",
          "icon-size": 0.8,
          "icon-rotate": ["get", "course"],
          "icon-allow-overlap": true,
          "text-allow-overlap": false,
          "text-optional": true,
          "text-variable-anchor": variableAnchors,
          visibility: stateAircraftPosVisibility,
          "text-field": ["get", "name"],
          "text-font": actorTextFont,
          "text-size": actorTextSize,
          "text-radial-offset": textRadialOffset,
          "text-justify": "auto",
        },
        paint: {
          "text-color": textColor,
          "text-halo-color": textHaloColor,
          "text-halo-width": actorTextHaloWidth,
        },
      },
      {
        id: "aircrafts.other.point",
        type: "symbol",
        source: "positions",
        filter: [
          "all",
          ["==", ["get", "type"], "aircraft"],
          [
            "!",
            ["in", ["get", "actor"], ["literal", ["ngo", "state", "frontex"]]],
          ],
        ],
        minzoom: 0,
        layout: {
          "icon-image": "airplane_grey",
          "icon-size": 0.6,
          "icon-rotate": ["get", "course"],
          "icon-allow-overlap": true,
          "text-allow-overlap": false,
          "text-optional": true,
          "text-variable-anchor": variableAnchors,
          visibility: otherAircraftPosVisibility,
          "text-field": ["get", "name"],
          "text-font": actorTextFont,
          "text-size": actorTextSize,
          "text-radial-offset": textRadialOffset,
          "text-justify": "auto",
        },
        paint: {
          "icon-opacity": isDark ? 0.9 : 0.4,
          "text-color": textColor,
          "text-halo-color": textHaloColor,
          "text-halo-width": actorTextHaloWidth,
        },
      },
      {
        id: "aircrafts.ngo.point",
        type: "symbol",
        source: "positions",
        filter: [
          "all",
          ["==", ["get", "type"], "aircraft"],
          ["==", ["get", "actor"], "ngo"],
        ],
        minzoom: 0,
        layout: {
          "icon-image": "airplane_orange",
          "icon-size": 0.8,
          "icon-rotate": ["get", "course"],
          "icon-allow-overlap": true,
          "text-allow-overlap": false,
          "text-optional": true,
          "text-variable-anchor": variableAnchors,
          visibility: ngoAircraftPosVisibility,
          "text-field": ["get", "name"],
          "text-font": actorTextFont,
          "text-size": actorTextSize,
          "text-radial-offset": textRadialOffset,
          "text-justify": "auto",
        },
        paint: {
          "text-color": textColor,
          "text-halo-color": textHaloColor,
          "text-halo-width": actorTextHaloWidth,
        },
      },

      {
        id: "ships.ngo.point",
        type: "symbol",
        source: "positions",
        filter: [
          "all",
          ["==", ["get", "type"], "ship"],
          ["==", ["get", "favourite"], true],
        ],
        minzoom: 0,
        layout: {
          "icon-image": "triangle_yellow",
          "icon-size": 0.75,
          "icon-rotate": ["get", "course"],
          "icon-allow-overlap": true,
          "text-allow-overlap": false,
          "text-optional": true,
          "text-variable-anchor": variableAnchors,
          visibility: favShipPosVisibility,
          "text-field": ["coalesce", ["get", "name"], ["get", "id"]],
          "text-font": actorTextFont,
          "text-size": actorTextSize,
          "text-radial-offset": textRadialOffset,
          "text-justify": "auto",
        },
        paint: {
          "icon-color": colors.shipsNgo,
          "icon-opacity": 1,
          "text-color": textColor,
          "text-halo-color": textHaloColor,
          "text-halo-width": actorTextHaloWidth,
        },
      },
    ],
    caseLayers: [
      {
        id: "case-tracks",
        type: "line",
        source: "cases",
        filter: ["==", ["get", "type"], "case-track"],
        paint: {
          "line-color": colors.caseTrack,
          "line-width": 2,
          "line-opacity": isDark ? 0.9 : 0.7,
          "line-emissive-strength": defaultEmissiveStrength,
        },
      },
      {
        id: "cases",
        type: "symbol",
        source: "cases",
        filter: ["==", ["get", "type"], "case"],
        layout: {
          "text-field": ["coalesce", ["get", "shape"], "●"],
          "text-font": ["Arial Unicode MS Regular", "Open Sans Bold"],
          "text-size": ["case", ["==", ["get", "is_latest"], true], 16, 14],
          "text-allow-overlap": true,
          "text-ignore-placement": true,
        },
        paint: {
          "text-color": [
            "case",
            [
              "==",
              ["downcase", ["coalesce", ["get", "position_type"], ""]],
              "orbit",
            ],
            colors.casePointOrbit,
            [
              "coalesce",
              ["get", "color"],
              [
                "case",
                ["==", ["get", "is_latest"], true],
                colors.casePoint,
                colors.casePointOld,
              ],
            ],
          ],
          "text-opacity": 1,
          "text-halo-color": "#ffffff",
          "text-halo-width": 2,
          "text-halo-blur": 0,
          "text-emissive-strength": defaultEmissiveStrength,
        },
      },
      {
        id: "case-labels",
        type: "symbol",
        source: "cases",
        filter: [
          "all",
          ["==", ["get", "type"], "case"],
          ["==", ["get", "is_latest"], true],
          ["==", ["coalesce", ["get", "show_label"], true], true],
        ],
        minzoom: 0,
        layout: {
          "text-field": ["get", "short_name"],
          "text-font": ["Open Sans Regular"],
          "text-size": 10,
          "text-variable-anchor": variableAnchors,
          "text-radial-offset": textRadialOffset,
          "text-justify": "auto",
        },
        paint: {
          "text-color": textColor,
          "text-halo-color": textHaloColor,
          "text-halo-width": textHaloWidth,
        },
      },
    ],
    fplLayer: {
      id: "fpl-track-layer",
      type: "line",
      source: "fpl-track",
      paint: {
        "line-color": colors.fplTrack,
        "line-width": 3,
        "line-dasharray": [2, 2],
        "line-emissive-strength": defaultEmissiveStrength,
      },
    },
  };
};
