const latLonDecimalRegex =
  /^\s*(-?\d{1,2}(?:\.\d+)?)[,/\s]+(-?\d{1,3}(?:\.\d+)?)\s*$/i;
const directionalDecimalRegex =
  /^\s*([NS])\s*(\d{1,2}(?:\.\d+)?)(?:\s*,\s*|\s+)([EW])\s*(\d{1,3}(?:\.\d+)?)\s*$/i;
const dmsRegex =
  /([0-8]?\d)\s*°\s*([0-5]?\d)\s*['‘]?\s*(?:([0-5]?\d(?:\.\d+)?))?\s*["“]?\s*([NS])\s*,?\s*(1[0-7]\d|[0-9]?\d)\s*°\s*([0-5]?\d)\s*['‘]?\s*(?:([0-5]?\d(?:\.\d+)?))?\s*["“]?\s*([EW])/i;
const dmWithUnitsRegex =
  /^\s*(\d{1,2})[dD]\s*(\d{1,2})[mM]?\s*([NS])?\s*[/,\-\s]\s*(\d{1,3})[dD]\s*(\d{1,2})[mM]?\s*([EW])?\s*$/i;
const ddmmDddmmRegex = /^\s*(\d{4})\s*[/,]\s*(\d{5})\s*$/;
const dmsWithSpacesRegex =
  /^\s*(\d{1,2})\s+(\d{1,2})(?:\s+(\d{1,2}(?:\.\d+)?))?\s*([NS])?\s*[/,]\s*(\d{1,3})\s+(\d{1,2})(?:\s+(\d{1,2}(?:\.\d+)?))?\s*([EW])?\s*$/i;
const ddMmNDddMmERegex =
  /^\s*(\d{1,2})\s(\d{1,2})\s([NS])\s(\d{1,3})\s(\d{1,2})\s([EW])\s*$/i;
const directionDdMmRegex =
  /^\s*([NS])\s*(\d{1,2})°\s*(\d{1,2}(?:\.\d+)?)'\s+([EW])\s*(\d{1,3})°\s*(\d{1,2}(?:\.\d+)?)'\s*$/i;
const compactDirectionalRegex = /^([NS])\s*(\d{6,8})(?:\s*,\s*|\s+)([EW])\s*(\d{6,8})\s*$/i;
const directionalDmsWithSymbolsRegex = /^\s*([NS])\s*(\d{1,2})\s*°\s*(\d{1,2})\s*['‘]\s*(\d{1,2}(?:\.\d+)?)\s*["“']{1,2}\s*,\s*([EW])\s*(\d{1,3})\s*°\s*(\d{1,2})\s*['‘]\s*(\d{1,2}(?:\.\d+)?)\s*["“']{1,2}\s*$/i;
const latLonDmsWithSymbolsRegex = /^\s*Lat\s*(\d{1,2})\s*°\s*(\d{1,2})\s*['‘]\s*(\d{1,2}(?:\.\d+)?)\s*["“']{1,2}\s*,\s*Lon\s*(\d{1,3})\s*°\s*(\d{1,2})\s*['‘]\s*(\d{1,2}(?:\.\d+)?)\s*["“']{1,2}\s*$/i;
const directionalDmsWithImpliedDecimalSecondsRegex = /^\s*([NS])\s*(\d{1,2})\s+(\d{1,2})\s+(\d{3})\s*,?\s*([EW])\s*(\d{1,3})\s+(\d{1,2})\s+(\d{3})\s*$/i;
const directionalDmWithImpliedDecimalMinutesRegex = /^\s*([NS])\s*(\d{1,2})\s+(\d{1,2})\s+(\d+)\s*,?\s*([EW])\s*(\d{1,3})\s+(\d{1,2})\s+(\d+)\s*$/i;

function dmsStandardParse(str, regex) {
  const match = str.match(regex);
  if (!match) return null;
  const lat = CoordinateParser.dmsToDecimal(
    match[1],
    match[2],
    match[3] || 0,
    match[4]?.toUpperCase(),
  );
  const lng = CoordinateParser.dmsToDecimal(
    match[5],
    match[6],
    match[7] || 0,
    match[8]?.toUpperCase(),
  );
  return { lat, lng };
}

function dmStandardParse(str, regex) {
  const match = str.match(regex);
  if (!match) return null;
  const lat = CoordinateParser.dmsToDecimal(
    match[1],
    match[2],
    0,
    match[3]?.toUpperCase(),
  );
  const lng = CoordinateParser.dmsToDecimal(
    match[4],
    match[5],
    0,
    match[6]?.toUpperCase(),
  );
  return { lat, lng };
}

export class CoordinateParser {
  static dmsToDecimal(degrees, minutes, seconds, direction) {
    let decimal =
      parseFloat(degrees) +
      parseFloat(minutes) / 60 +
      parseFloat(seconds) / 3600;
    if (direction === "S" || direction === "W") {
      decimal = -decimal;
    }
    return decimal;
  }

  constructor() {
    this.parsers = [
      {
        name: "Lat, Lon (Decimal)",
        // e.g. 35.123, 12.456
        regex: latLonDecimalRegex,
        parse: (str) => {
          const match = str.match(latLonDecimalRegex);
          if (!match) return null;
          return { lat: parseFloat(match[1]), lng: parseFloat(match[2]) };
        },
      },
      {
        name: "Directional Decimal",
        // e.g. N 30.01, E12.4201
        regex: directionalDecimalRegex,
        parse: (str) => {
          const match = str.match(directionalDecimalRegex);
          if (!match) return null;
          let lat = parseFloat(match[2]);
          if (match[1].toUpperCase() === "S") {
            lat = -lat;
          }
          let lng = parseFloat(match[4]);
          if (match[3].toUpperCase() === "W") {
            lng = -lng;
          }
          return { lat, lng };
        },
      },
      {
        name: "DMS with Degree and Minute symbols",
        // e.g. 35° 30' 0" N, 12° 30' 0" E
        regex: dmsRegex,
        parse: (str) => dmsStandardParse(str, dmsRegex),
      },
      {
        name: "DM with shorthand",
        // e.g. 12d 34m N / 123d 45m E
        regex: dmWithUnitsRegex,
        parse: (str) => dmStandardParse(str, dmWithUnitsRegex),
      },
      {
        name: "DDMM/DDDMM",
        // e.g. 3530/01230
        regex: ddmmDddmmRegex,
        parse: (str) => {
          const match = str.match(ddmmDddmmRegex);
          if (!match) return null;
          const latD = match[1].substring(0, 2);
          const latM = match[1].substring(2, 4);
          const lonD = match[2].substring(0, 3);
          const lonM = match[2].substring(3, 5);
          const lat = CoordinateParser.dmsToDecimal(latD, latM, 0, null);
          const lng = CoordinateParser.dmsToDecimal(lonD, lonM, 0, null);
          return { lat, lng };
        },
      },
      {
        name: "DMS with spaces and slash",
        // e.g. 35 30 0 N / 12 30 0 E
        regex: dmsWithSpacesRegex,
        parse: (str) => dmsStandardParse(str, dmsWithSpacesRegex),
      },
      {
        name: "DMS with spaces and direction, no slash",
        // e.g. 34 02 N 012 03 E
        regex: ddMmNDddMmERegex,
        parse: (str) => dmStandardParse(str, ddMmNDddMmERegex),
      },
      {
        name: "Direction DD° MM.MMM'",
        // e.g. N 34° 29.471' E 012° 29.11'
        regex: directionDdMmRegex,
        parse: (str) => {
          const match = str.match(directionDdMmRegex);
          if (!match) return null;
          const lat = CoordinateParser.dmsToDecimal(
            match[2],
            match[3],
            0,
            match[1].toUpperCase(),
          );
          const lng = CoordinateParser.dmsToDecimal(
            match[5],
            match[6],
            0,
            match[4].toUpperCase(),
          );
          return { lat, lng };
        },
      },
      {
        name: "Directional DDMMSS.s DDDMMSS.s",
        // e.g. N3029271 E01219010
        regex: compactDirectionalRegex,
        parse: (str) => {
          const match = str.match(compactDirectionalRegex);
          if (!match) return null;
          const latStr = match[2];
          const lonStr = match[4];

          const lat = CoordinateParser.dmsToDecimal(
            latStr.substring(0, 2), // DD
            latStr.substring(2, 4), // MM
            latStr.length > 6
              ? `${latStr.substring(4, 6)}.${latStr.substring(6)}`
              : latStr.substring(4, 6), // SS.s or SS.ss
            match[1].toUpperCase(),
          );
          const lng = CoordinateParser.dmsToDecimal(
            lonStr.substring(0, 3), // DDD
            lonStr.substring(3, 5), // MM
            lonStr.length > 7
              ? `${lonStr.substring(5, 7)}.${lonStr.substring(7)}`
              : lonStr.substring(5, 7), // SS or SS.ss
            match[3].toUpperCase(),
          );
          return { lat, lng };
        },
      },
      {
        name: "Directional DDMM.mm DDDMM.mm",
        // e.g. N3029271 E0121901
        regex: compactDirectionalRegex,
        parse: (str) => {
          const match = str.match(compactDirectionalRegex);
          if (!match) return null;
          const latStr = match[2];
          const lonStr = match[4];

          const lat = CoordinateParser.dmsToDecimal(
            latStr.substring(0, 2), // DD
            parseFloat(`${latStr.substring(2, 4)}.${latStr.substring(4, 7)}`), // MM.mmm
            0,
            match[1].toUpperCase(),
          );
          const lng = CoordinateParser.dmsToDecimal(
            lonStr.substring(0, 3), // DDD
            parseFloat(`${lonStr.substring(3, 5)}.${lonStr.substring(5, 7)}`), // MM.mm
            0,
            match[3].toUpperCase(),
          );
          return { lat, lng };
        },
      },
      {
        name: "Directional DMS with symbols",
        // e.g. N38° 01'04.3'', E015°23' 31.2''
        regex: directionalDmsWithSymbolsRegex,
        parse: (str) => {
          const match = str.match(directionalDmsWithSymbolsRegex);
          if (!match) return null;
          const lat = CoordinateParser.dmsToDecimal(
            match[2],
            match[3],
            match[4],
            match[1].toUpperCase(),
          );
          const lng = CoordinateParser.dmsToDecimal(
            match[6],
            match[7],
            match[8],
            match[5].toUpperCase(),
          );
          return { lat, lng };
        },
      },
      {
        name: "Lat/Lon DMS with symbols",
        // e.g. Lat 33° 01' 03.6'', Lon 017°22' 25.7''
        regex: latLonDmsWithSymbolsRegex,
        parse: (str) => {
          const match = str.match(latLonDmsWithSymbolsRegex);
          if (!match) return null;
          const lat = CoordinateParser.dmsToDecimal(
            match[1],
            match[2],
            match[3],
            null,
          );
          const lng = CoordinateParser.dmsToDecimal(
            match[4],
            match[5],
            match[6],
            null,
          );
          return { lat, lng };
        },
      },
      {
        name: "Directional DMS with implied decimal seconds",
        // e.g. N31 46 016, E012 04 363
        regex: directionalDmsWithImpliedDecimalSecondsRegex,
        parse: (str) => {
          const match = str.match(
            directionalDmsWithImpliedDecimalSecondsRegex,
          );
          if (!match) return null;
          const latSec = `${match[4].substring(0, 2)}.${match[4].substring(2)}`;
          const lonSec = `${match[8].substring(0, 2)}.${match[8].substring(2)}`;
          const lat = CoordinateParser.dmsToDecimal(
            match[2],
            match[3],
            latSec,
            match[1].toUpperCase(),
          );
          const lng = CoordinateParser.dmsToDecimal(
            match[6],
            match[7],
            lonSec,
            match[5].toUpperCase(),
          );
          return { lat, lng };
        },
      },
      {
        name: "Directional DM with implied decimal minutes",
        // e.g. N31 31 211, E011 10 4525
        regex: directionalDmWithImpliedDecimalMinutesRegex,
        parse: (str) => {
          const match = str.match(
            directionalDmWithImpliedDecimalMinutesRegex,
          );
          if (!match) return null;
          const latMin = `${match[3]}.${match[4]}`;
          const lonMin = `${match[7]}.${match[8]}`;
          const lat = CoordinateParser.dmsToDecimal(
            match[2],
            latMin,
            0,
            match[1].toUpperCase(),
          );
          const lng = CoordinateParser.dmsToDecimal(
            match[6],
            lonMin,
            0,
            match[5].toUpperCase(),
          );
          return { lat, lng };
        },
      },
    ];
  }

  findParsers(input) {
    return this.parsers.filter((p) => p.regex.test(input));
  }

  parse(input, parserName) {
    let parser;
    if (parserName) {
      parser = this.parsers.find((p) => p.name === parserName);
    } else {
      parser = this.parsers.find((p) => p.regex.test(input));
    }

    if (parser) {
      try {
        return parser.parse(input);
      } catch (e) {
        console.error("Failed to parse with", parser.name, e);
        return null;
      }
    }
    return null;
  }
}
