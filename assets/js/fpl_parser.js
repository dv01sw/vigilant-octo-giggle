export function parseFPL(xmlString) {
  try {
    const parser = new DOMParser();
    const xmlDoc = parser.parseFromString(xmlString, "text/xml");

    const errorNode = xmlDoc.querySelector("parsererror");
    if (errorNode) {
      console.error("Error parsing XML:", errorNode.textContent);
      return null;
    }

    const waypoints = xmlDoc.getElementsByTagName("waypoint");
    if (waypoints.length === 0) {
      return null;
    }

    const coordinates = Array.from(waypoints).map((wp) => {
      const lat = parseFloat(wp.querySelector("lat").textContent);
      const lon = parseFloat(wp.querySelector("lon").textContent);
      return [lon, lat];
    });

    return {
      type: "Feature",
      properties: {},
      geometry: {
        type: "LineString",
        coordinates: coordinates,
      },
    };
  } catch (e) {
    console.error("Error parsing FPL file", e);
    return null;
  }
}
