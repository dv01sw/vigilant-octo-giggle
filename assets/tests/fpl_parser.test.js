import { parseFPL } from "../js/fpl_parser.js";
import { JSDOM } from "jsdom";

globalThis.DOMParser = new JSDOM().window.DOMParser;

const fplXML = `<?xml version="1.0" encoding="utf-8"?>
<flight-plan xmlns="http://www8.garmin.com/xmlschemas/FlightPlan/v1">
<created>20250812T17:27:20Z</created>
<waypoint-table>
    <waypoint>
        <identifier>LICD</identifier>
        <type>AIRPORT</type>
        <lat>35.49805</lat>
        <lon>12.618333</lon>
    </waypoint>
    <waypoint>
        <identifier>34,90405N/13,20007E</identifier>
        <type></type>
        <lat>34.9040536</lat>
        <lon>13.2000704</lon>
    </waypoint>
    <waypoint>
        <identifier>34,91103N/12,18062E</identifier>
        <type></type>
        <lat>34.9110291</lat>
        <lon>12.1806216</lon>
    </waypoint>
</waypoint-table>
</flight-plan>`;

describe("FPL Parser", () => {
  it("should parse a valid FPL XML string and return a GeoJSON LineString", () => {
    const feature = parseFPL(fplXML);
    expect(feature.type).toBe("Feature");
    expect(feature.geometry.type).toBe("LineString");
    expect(feature.geometry.coordinates).toEqual([
      [12.618333, 35.49805],
      [13.2000704, 34.9040536],
      [12.1806216, 34.9110291],
    ]);
  });

  it("should return null for empty or invalid FPL XML", () => {
    const errorSpy = jest.spyOn(console, "error").mockImplementation(() => {});
    expect(parseFPL("")).toBe(null);
    expect(parseFPL("<root></root>")).toBe(null);
    expect(parseFPL("this is not xml")).toBe(null);
    errorSpy.mockRestore();
  });
});
