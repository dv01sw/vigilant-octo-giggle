import {
  calculateDistance,
  decimalToDMS,
  formatLatLonDMS,
  calculateHeading,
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
      expect(calculateHeading()).toBeNull();
      expect(calculateHeading(1, 2, 3)).toBeNull();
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

    it("should return null for array with less than 6 elements", () => {
      const positions = [
        [1, 1, 1],
        [2, 2, 2],
        [3, 3, 3],
        [4, 4, 4],
        [5, 5, 5],
      ];
      expect(calculateHeading(positions)).toBeNull();
    });

    it("should calculate heading from an array of positions", () => {
      // The implementation of this function uses the 4th and 6th elements from the array
      // to calculate heading from the 6th point to the 4th point.
      const positions = [
        ["p0", 10, 10], // ignored
        ["p1", 20, 20], // ignored
        ["p2", 30, 30], // ignored
        ["p3", 0, 1], // latest, used as point 2
        ["p4", 0, 0], // intermediate, ignored
        ["p5", 1, 0], // previous, used as point 1
      ];
      // Heading from (1N, 0E) to (0N, 1E) is approx 135 degrees.
      expect(calculateHeading(positions)).toBeCloseTo(135, 0);
    });
  });
});
