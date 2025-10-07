import { CoordinateParser } from "../js/coordinate_parser";

describe("CoordinateParser", () => {
  let parser;

  beforeAll(() => {
    parser = new CoordinateParser();
  });

  describe("Lat, Lon (Decimal) parser", () => {
    it("should parse a valid decimal coordinate string", () => {
      const input = "35.123, 12.456";
      const expected = { lat: 35.123, lng: 12.456 };
      expect(parser.parse(input, "Lat, Lon (Decimal)")).toEqual(expected);
    });

    it("should handle negative values", () => {
      const input = "-35.123, -12.456";
      const expected = { lat: -35.123, lng: -12.456 };
      expect(parser.parse(input, "Lat, Lon (Decimal)")).toEqual(expected);
    });

    it("should parse space-separated decimal coordinate string", () => {
      const input = "33.22 22.11";
      const expected = { lat: 33.22, lng: 22.11 };
      expect(parser.parse(input, "Lat, Lon (Decimal)")).toEqual(expected);
    });

    it("should parse slash-separated decimal coordinate string", () => {
      const input = "33.11 / 22.22";
      const expected = { lat: 33.11, lng: 22.22 };
      expect(parser.parse(input, "Lat, Lon (Decimal)")).toEqual(expected);
    });
  });

  describe("DMS parser with symbol parser", () => {
    it("should parse a valid DMS coordinate string", () => {
      const input = "35° 30' 0\" N, 12° 30' 0\" E";
      const result = parser.parse(input, "DMS with Degree and Minute symbols");
      expect(result.lat).toBeCloseTo(35.5);
      expect(result.lng).toBeCloseTo(12.5);
    });

    it("does not parse DMS without symbols", () => {
      const input = "35 30 0 N, 12 30 0 E";
      const result = parser.parse(input, "DMS with Degree and Minute symbols");
      expect(result).toBeNull();
    });

    it("should handle S and W directions", () => {
      const input = "35° 30' 0\" S, 12° 30' 0\" W";
      const result = parser.parse(input, "DMS with Degree and Minute symbols");
      expect(result.lat).toBeCloseTo(-35.5);
      expect(result.lng).toBeCloseTo(-12.5);
    });
  });

  describe("DM with units parser", () => {
    it("should parse DDd MMm N / DDDd MMm E format", () => {
      const input = "12d 34m N / 123d 45m E";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(12 + 34 / 60);
      expect(result.lng).toBeCloseTo(123 + 45 / 60);
    });

    it("should parse with different separators", () => {
      const input = "12D 34M S - 123D 45M W";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(-(12 + 34 / 60));
      expect(result.lng).toBeCloseTo(-(123 + 45 / 60));
    });

    it("should parse with comma separator", () => {
      const input = "12d 34m N , 123d 45m E";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(12 + 34 / 60);
      expect(result.lng).toBeCloseTo(123 + 45 / 60);
    });

    it("should parse without direction characters", () => {
      const input = "12d 34m / 123d 45m";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(12 + 34 / 60);
      expect(result.lng).toBeCloseTo(123 + 45 / 60);
    });

    it("should parse without minute marker", () => {
      const input = "12d 34 / 123d 45";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(12 + 34 / 60);
      expect(result.lng).toBeCloseTo(123 + 45 / 60);
    });
  });

  describe("DDMM/DDDMM parser", () => {
    it("should parse DDMM/DDDMM format", () => {
      const input = "3530/01230";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(35.5);
      expect(result.lng).toBeCloseTo(12.5);
    });

    it("should handle surrounding whitespace", () => {
      const input = "  3530 / 01230  ";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(35.5);
      expect(result.lng).toBeCloseTo(12.5);
    });

    it("should handle comma separator", () => {
      const input = "3530,01230";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(35.5);
      expect(result.lng).toBeCloseTo(12.5);
    });

    it("should return null for invalid format", () => {
      const input = "3530/1230"; // lon is too short
      expect(parser.parse(input, "DDMM/DDDMM")).toBeNull();
    });
  });

  describe("DMS with spaces parser", () => {
    it("should parse DD MM SS N / DDD MM SS E format", () => {
      const input = "35 30 0 N / 12 30 0 E";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(35.5);
      expect(result.lng).toBeCloseTo(12.5);
    });

    it("should parse with comma separator", () => {
      const input = "35 30 0 N , 12 30 0 E";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(35.5);
      expect(result.lng).toBeCloseTo(12.5);
    });

    it("should parse without seconds", () => {
      const input = "35 30 S / 12 30 W";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(-35.5);
      expect(result.lng).toBeCloseTo(-12.5);
    });

    it("should parse without direction", () => {
      const input = "35 30 / 12 30";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(35.5);
      expect(result.lng).toBeCloseTo(12.5);
    });

    it("should parse with decimal seconds", () => {
      const input = "35 30 30.5 N / 12 30 30.5 E";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(35 + 30 / 60 + 30.5 / 3600);
      expect(result.lng).toBeCloseTo(12 + 30 / 60 + 30.5 / 3600);
    });
  });

  describe("DMS with spaces and direction, no slash", () => {
    it("should parse DD MM N / DDD MM E format", () => {
      const input = "34 02 N 012 03 E";
      const result = parser.parse(
        input,
        "DMS with spaces and direction, no slash",
      );
      expect(result.lat).toBeCloseTo(34 + 2 / 60);
      expect(result.lng).toBeCloseTo(12 + 3 / 60);
    });

    it("should parse with single-digit minutes", () => {
      const input = "33 0 N 013 02 E";
      const result = parser.parse(
        input,
        "DMS with spaces and direction, no slash",
      );
      expect(result.lat).toBeCloseTo(33);
      expect(result.lng).toBeCloseTo(13 + 2 / 60);
    });
  });

  describe("Degrees Minutes with direction prefix", () => {
    it("should parse N DD° MM.MMM' E DDD° MM.MMM' format", () => {
      const input = "N 34° 29.471' E 012° 29.11'";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(34 + 29.471 / 60);
      expect(result.lng).toBeCloseTo(12 + 29.11 / 60);
    });
  });

  describe("Directional Decimal parser", () => {
    it("should parse N DD.ddd, E DDD.ddd format", () => {
      const input = "N 30.01, E12.4201";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(30.01);
      expect(result.lng).toBeCloseTo(12.4201);
    });

    it("should handle S and W directions", () => {
      const input = "S 30.01, W12.4201";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(-30.01);
      expect(result.lng).toBeCloseTo(-12.4201);
    });

    it("should handle space separator", () => {
      const input = "N 30.01 E12.4201";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(30.01);
      expect(result.lng).toBeCloseTo(12.4201);
    });

    it("should handle no space around comma", () => {
      const input = "N30.01,E12.4201";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(30.01);
      expect(result.lng).toBeCloseTo(12.4201);
    });

    it("should be lenient with whitespace", () => {
      const input = "N   30.01  ,  E   12.4201";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(30.01);
      expect(result.lng).toBeCloseTo(12.4201);
    });
  });

  describe("Directional DDMMSS.s DDDMMSS parser", () => {
    it("should parse NDDMMSSs EDDDMMSS format", () => {
      const input = "N3029271 E0121901";
      const result = parser.parse(input, "Directional DDMMSS.s DDDMMSS.s");
      // lat: 30d 29m 27.1s
      // lon: 12d 19m 1s
      expect(result.lat).toBeCloseTo(30 + 29 / 60 + 27.1 / 3600);
      expect(result.lng).toBeCloseTo(12 + 19 / 60 + 1 / 3600);
    });

    it("should parse with multiple spaces", () => {
      const input = "N3029271  E0121901";
      const result = parser.parse(input, "Directional DDMMSS.s DDDMMSS.s");
      expect(result.lat).toBeCloseTo(30 + 29 / 60 + 27.1 / 3600);
      expect(result.lng).toBeCloseTo(12 + 19 / 60 + 1 / 3600);
    });

    it("should handle S and W directions", () => {
      const input = "S3029271 W0121901";
      const result = parser.parse(input, "Directional DDMMSS.s DDDMMSS.s");
      expect(result.lat).toBeCloseTo(-(30 + 29 / 60 + 27.1 / 3600));
      expect(result.lng).toBeCloseTo(-(12 + 19 / 60 + 1 / 3600));
    });

    it("should parse with comma separator", () => {
      const input = "N3029271,E0121901";
      const result = parser.parse(input, "Directional DDMMSS.s DDDMMSS.s");
      expect(result.lat).toBeCloseTo(30 + 29 / 60 + 27.1 / 3600);
      expect(result.lng).toBeCloseTo(12 + 19 / 60 + 1 / 3600);
    });

    it("should parse with space after direction", () => {
      const input = "N 3029271 E 0121901";
      const result = parser.parse(input, "Directional DDMMSS.s DDDMMSS.s");
      expect(result.lat).toBeCloseTo(30 + 29 / 60 + 27.1 / 3600);
      expect(result.lng).toBeCloseTo(12 + 19 / 60 + 1 / 3600);
    });

    it("should parse with space after direction and comma separator", () => {
      const input = "N 3029271, E 0121901";
      const result = parser.parse(input, "Directional DDMMSS.s DDDMMSS.s");
      expect(result.lat).toBeCloseTo(30 + 29 / 60 + 27.1 / 3600);
      expect(result.lng).toBeCloseTo(12 + 19 / 60 + 1 / 3600);
    });
  });

  describe("Directional DDMM.mmm DDDMM.mm parser", () => {
    it("should parse NDDMMmmm EDDDMMmm format", () => {
      const input = "N3029271 E0121901";
      const result = parser.parse(input, "Directional DDMM.mm DDDMM.mm");
      // lat: 30d 29.271m
      // lon: 12d 19.01m
      expect(result.lat).toBeCloseTo(30 + 29.271 / 60);
      expect(result.lng).toBeCloseTo(12 + 19.01 / 60);
    });

    it("should parse with multiple spaces", () => {
      const input = "N3029271  E0121901";
      const result = parser.parse(input, "Directional DDMM.mm DDDMM.mm");
      expect(result.lat).toBeCloseTo(30 + 29.271 / 60);
      expect(result.lng).toBeCloseTo(12 + 19.01 / 60);
    });

    it("should handle S and W directions", () => {
      const input = "S3029271 W0121901";
      const result = parser.parse(input, "Directional DDMM.mm DDDMM.mm");
      expect(result.lat).toBeCloseTo(-(30 + 29.271 / 60));
      expect(result.lng).toBeCloseTo(-(12 + 19.01 / 60));
    });

    it("should parse with comma separator", () => {
      const input = "N3029271,E0121901";
      const result = parser.parse(input, "Directional DDMM.mm DDDMM.mm");
      expect(result.lat).toBeCloseTo(30 + 29.271 / 60);
      expect(result.lng).toBeCloseTo(12 + 19.01 / 60);
    });

    it("should parse with space after direction", () => {
      const input = "N 3029271 E 0121901";
      const result = parser.parse(input, "Directional DDMM.mm DDDMM.mm");
      expect(result.lat).toBeCloseTo(30 + 29.271 / 60);
      expect(result.lng).toBeCloseTo(12 + 19.01 / 60);
    });

    it("should parse with space after direction and comma separator", () => {
      const input = "N 3029271, E 0121901";
      const result = parser.parse(input, "Directional DDMM.mm DDDMM.mm");
      expect(result.lat).toBeCloseTo(30 + 29.271 / 60);
      expect(result.lng).toBeCloseTo(12 + 19.01 / 60);
    });
  });

  describe("Directional DMS with symbols parser", () => {
    it("should parse N DD° MM'SS.s'' E DDD° MM' SS.s'' format", () => {
      const input = "N38° 01'04.3'', E015°23' 31.2''";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(38 + 1 / 60 + 4.3 / 3600);
      expect(result.lng).toBeCloseTo(15 + 23 / 60 + 31.2 / 3600);
    });

    it("should be lenient with whitespace", () => {
      const input = "N 38 ° 01 ' 04.3 '' , E 015 ° 23 ' 31.2 ''";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(38 + 1 / 60 + 4.3 / 3600);
      expect(result.lng).toBeCloseTo(15 + 23 / 60 + 31.2 / 3600);
    });

    it("should handle S and W directions", () => {
      const input = "S38°01'04.3\", W015°23'31.2\"";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(-(38 + 1 / 60 + 4.3 / 3600));
      expect(result.lng).toBeCloseTo(-(15 + 23 / 60 + 31.2 / 3600));
    });
  });

  describe("Lat/Lon DMS with symbols parser", () => {
    it("should parse Lat DD° MM' SS.s'', Lon DDD° MM' SS.s'' format", () => {
      const input = "Lat 33° 01' 03.6'', Lon 017°22' 25.7''";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(33 + 1 / 60 + 3.6 / 3600);
      expect(result.lng).toBeCloseTo(17 + 22 / 60 + 25.7 / 3600);
    });

    it("should be lenient with whitespace", () => {
      const input = "Lat  33°01'03.6'' ,  Lon  017°22'25.7''";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(33 + 1 / 60 + 3.6 / 3600);
      expect(result.lng).toBeCloseTo(17 + 22 / 60 + 25.7 / 3600);
    });
  });

  describe("Directional DMS with implied decimal seconds parser", () => {
    it("should parse N DD MM SSS, E DDD MM SSS format", () => {
      const input = "N31 46 016, E012 04 363";
      const result = parser.parse(input);
      // N31 46 01.6, E012 04 36.3
      expect(result.lat).toBeCloseTo(31 + 46 / 60 + 1.6 / 3600);
      expect(result.lng).toBeCloseTo(12 + 4 / 60 + 36.3 / 3600);
    });

    it("should handle S and W directions", () => {
      const input = "S31 46 016, W012 04 363";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(-(31 + 46 / 60 + 1.6 / 3600));
      expect(result.lng).toBeCloseTo(-(12 + 4 / 60 + 36.3 / 3600));
    });

    it("should be lenient with whitespace", () => {
      const input = "N 31   46   016,   E 012   04   363";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(31 + 46 / 60 + 1.6 / 3600);
      expect(result.lng).toBeCloseTo(12 + 4 / 60 + 36.3 / 3600);
    });

    it("should parse without comma separator", () => {
      const input = "N31 46 016 E012 04 363";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(31 + 46 / 60 + 1.6 / 3600);
      expect(result.lng).toBeCloseTo(12 + 4 / 60 + 36.3 / 3600);
    });
  });

  describe("Directional DM with implied decimal minutes parser", () => {
    it("should parse N DD MM MMM, E DDD MM MMMM format", () => {
      const input = "N31 31 211, E011 10 4525";
      const result = parser.parse(input);
      // N31 31.211, E011 10.4525
      expect(result.lat).toBeCloseTo(31 + 31.211 / 60);
      expect(result.lng).toBeCloseTo(11 + 10.4525 / 60);
    });

    it("should handle S and W directions", () => {
      const input = "S31 31 211, W011 10 4525";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(-(31 + 31.211 / 60));
      expect(result.lng).toBeCloseTo(-(11 + 10.4525 / 60));
    });

    it("should be lenient with whitespace", () => {
      const input = "N 31   31   211,   E 011   10   4525";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(31 + 31.211 / 60);
      expect(result.lng).toBeCloseTo(11 + 10.4525 / 60);
    });

    it("should parse without comma separator", () => {
      const input = "N31 31 211 E011 10 4525";
      const result = parser.parse(input);
      expect(result.lat).toBeCloseTo(31 + 31.211 / 60);
      expect(result.lng).toBeCloseTo(11 + 10.4525 / 60);
    });
  });

  describe("parser auto-detection", () => {
    it("should find multiple parsers for ambiguous input", () => {
      const matchingParsers = parser.findParsers("N3029271 E0121901");
      expect(matchingParsers.length).toBe(2);
      expect(matchingParsers.map((p) => p.name)).toEqual([
        "Directional DDMMSS.s DDDMMSS.s",
        "Directional DDMM.mm DDDMM.mm",
      ]);
    });

    it("should find the correct parser for input", () => {
      let result = parser.parse("35.123, 12.456");
      expect(result).not.toBeNull();
      expect(result.lat).toEqual(35.123);
      expect(result.lng).toEqual(12.456);

      result = parser.parse("35° 30' 0\" N, 12° 30' 0\" E");
      expect(result).not.toBeNull();
      expect(result.lat).toBeCloseTo(35.5);
      expect(result.lng).toBeCloseTo(12.5);

      result = parser.parse("12d 34m N / 123d 45m E");
      expect(result).not.toBeNull();
      expect(result.lat).toBeCloseTo(12 + 34 / 60);
      expect(result.lng).toBeCloseTo(123 + 45 / 60);

      result = parser.parse("3530/01230");
      expect(result).not.toBeNull();
      expect(result.lat).toBeCloseTo(35.5);
      expect(result.lng).toBeCloseTo(12.5);

      result = parser.parse("35 30 0 N / 12 30 0 E");
      expect(result).not.toBeNull();
      expect(result.lat).toBeCloseTo(35.5);
      expect(result.lng).toBeCloseTo(12.5);

      // This is ambiguous. Without a specified parser, it matches the first defined parser.
      result = parser.parse("N3029271 E0121901");
      expect(result).not.toBeNull();
      expect(result.lat).toBeCloseTo(30 + 29 / 60 + 27.1 / 3600);
      expect(result.lng).toBeCloseTo(12 + 19 / 60 + 1 / 3600);
    });

    it("incomplete input does not match any parser returns null", () => {
      const input = "22.22";
      const result = parser.parse(input);
      expect(result).toBeNull();
    });
  });
});
