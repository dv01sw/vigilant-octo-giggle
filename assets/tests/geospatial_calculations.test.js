import {
  calculateDistance,
  decimalToDMS,
  formatLatLonDMS,
  calculateHeading,
  calculateSpeed,
} from "../js/geospatial_calculations";

describe("GeospatialCalculations", () => {
  describe("calculateDistance", () => {
    it("should return 0 for the same point", () => {
      expect(calculateDistance(35.123, 12.456, 35.123, 12.456)).toBe(0);
    });

    it("should calculate the distance between two points", () => {
      // Paris to New York
      const lat1 = 48.8566,
        lon1 = 2.3522;
      const lat2 = 40.7128,
        lon2 = -74.006;
      expect(calculateDistance(lat1, lon1, lat2, lon2)).toBeCloseTo(5837, 0);
    });

    it("should calculate distance with position objects", () => {
      const p1 = { lat: 48.8566, lon: 2.3522 };
      const p2 = { lat: 40.7128, lng: -74.006 };
      expect(calculateDistance(p1, p2)).toBeCloseTo(5837, 0);
    });

    it("should calculate distance with position arrays", () => {
      const p1 = ["", 48.8566, 2.3522];
      const p2 = ["", 40.7128, -74.006];
      expect(calculateDistance(p1, p2)).toBeCloseTo(5837, 0);
    });
  });

  describe("decimalToDMS", () => {
    it("should convert positive latitude", () => {
      expect(decimalToDMS(35.5, true)).toBe("35 30 00 N");
    });

    it("should convert negative latitude", () => {
      expect(decimalToDMS(-35.5, true)).toBe("35 30 00 S");
    });

    it("should convert positive longitude", () => {
      expect(decimalToDMS(12.5, false)).toBe("012 30 00 E");
    });

    it("should convert negative longitude", () => {
      expect(decimalToDMS(-12.5, false)).toBe("012 30 00 W");
    });

    it("should pad degrees correctly for latitude", () => {
      expect(decimalToDMS(5.5, true)).toBe("05 30 00 N");
    });

    it("should pad degrees correctly for longitude", () => {
      expect(decimalToDMS(12.5, false)).toBe("012 30 00 E");
    });

    it("should pad degrees correctly for single digit longitude", () => {
      expect(decimalToDMS(5.5, false)).toBe("005 30 00 E");
    });
  });

  describe("formatLatLonDMS", () => {
    it("should format a lat/lon pair into DMS", () => {
      const lat = 35.5;
      const lon = -12.5;
      expect(formatLatLonDMS(lat, lon)).toBe("35 30 00 N / 012 30 00 W");
    });

    it("should correctly handle rounding of seconds", () => {
      const lat = 32 + 20 / 60; // 32.333...
      const lon = 12 + 2 / 60; // 12.0333...
      expect(formatLatLonDMS(lat, lon)).toBe("32 20 00 N / 012 02 00 E");
    });
  });

  describe("calculateHeading", () => {
    it("should return null if not enough arguments", () => {
      expect(calculateHeading()).toBe(NaN);
      expect(calculateHeading(1, 2, 3)).toBe(NaN);
    });

    it("should calculate heading with 4 arguments", () => {
      // North
      expect(calculateHeading(0, 0, 1, 0)).toBe(0);
      // East
      expect(calculateHeading(0, 0, 0, 1)).toBe(90);
      // South
      expect(calculateHeading(0, 0, -1, 0)).toBe(180);
      // West
      expect(calculateHeading(0, 0, 0, -1)).toBe(270);
    });

    it("should calculate a specific real-world heading", () => {
      const lat1 = 35.468445,
        lon1 = 12.402191;
      const lat2 = 35.479416,
        lon2 = 12.47889;
      // heading from 80 degrees
      expect(calculateHeading(lat1, lon1, lat2, lon2)).toBe(80);
    });

    it("should calculate heading with position objects", () => {
      // East
      const p1 = { lat: 0, lon: 0 };
      const p2 = { lat: 0, lng: 1 };
      expect(calculateHeading(p1, p2)).toBe(90);
    });

    it("should calculate heading with position arrays", () => {
      // South
      const p1 = ["", 0, 0];
      const p2 = ["", -1, 0];
      expect(calculateHeading(p1, p2)).toBe(180);
    });
  });

  describe("calculateSpeed", () => {
    it("should return null if one of the positions is missing", () => {
      const pos1 = ["2023-01-01T00:00:00Z", 40.7128, -74.006];
      expect(calculateSpeed(pos1, null)).toBe(NaN);
      expect(calculateSpeed(null, pos1)).toBe(NaN);
    });

    it("should calculate speed in knots", () => {
      // New York to roughly 169 km east in 1 hour
      const pos1 = ["2023-01-01T00:00:00Z", 40.7128, -74.006];
      const pos2 = ["2023-01-01T01:00:00Z", 40.7128, -72.006]; // Approx 169km away.
      expect(calculateSpeed(pos1, pos2)).toBeCloseTo(91, 0);
    });

    it("should calculate speed in knots with position objects", () => {
      // New York to roughly 169 km east in 1 hour
      const pos1 = {
        timestamp: "2023-01-01T00:00:00Z",
        lat: 40.7128,
        lng: -74.006,
      };
      const pos2 = {
        timestamp: "2023-01-01T01:00:00Z",
        lat: 40.7128,
        lon: -72.006,
      };
      expect(calculateSpeed(pos1, pos2)).toBeCloseTo(91, 0);
    });

    it("should return null for invalid object properties", () => {
      const pos1 = {
        timestamp: "2023-01-01T00:00:00Z",
        lat: 40.7128,
        lng: -74.006,
      };
      const pos2 = { timestamp: "2023-01-01T01:00:00Z", lat: 40.7128 };
      expect(calculateSpeed(pos1, pos2)).toBe(NaN);
    });

    it("should return null for zero time difference and non-zero distance", () => {
      const pos1 = ["2023-01-01T00:00:00Z", 40.7128, -74.006];
      const pos2 = ["2023-01-01T00:00:00Z", 40.7128, -72.006];
      expect(calculateSpeed(pos1, pos2)).toBe(NaN);
    });

    it("should return 0 for zero distance", () => {
      const pos1 = ["2023-01-01T00:00:00Z", 40.7128, -74.006];
      const pos2 = ["2023-01-01T01:00:00Z", 40.7128, -74.006];
      expect(calculateSpeed(pos1, pos2)).toBe(0);
    });

    it("should return 0 for zero distance and zero time difference", () => {
      const pos1 = ["2023-01-01T00:00:00Z", 40.7128, -74.006];
      const pos2 = ["2023-01-01T00:00:00Z", 40.7128, -74.006];
      expect(calculateSpeed(pos1, pos2)).toBe(0);
    });
  });
});
