export function calculateDistance(...args) {
  const data = _normalizeArgs(...args);
  if (!data) return null;
  const { lat1, lon1, lat2, lon2 } = data;

  // Haversine formula to calculate distance between two points
  const R = 6371; // Radius of the earth in km
  const dLat = deg2rad(lat2 - lat1);
  const dLon = deg2rad(lon2 - lon1);
  const haversineA =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(deg2rad(lat1)) *
      Math.cos(deg2rad(lat2)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
  const haversineC =
    2 * Math.atan2(Math.sqrt(haversineA), Math.sqrt(1 - haversineA));
  return R * haversineC; // Distance in km
}

export function decimalToDMS(decimal, isLatitude) {
  const absolute = Math.abs(decimal);
  let degrees = Math.floor(absolute);
  const minutesNotTruncated = (absolute - degrees) * 60;
  let minutes = Math.floor(minutesNotTruncated);
  let seconds = Math.round((minutesNotTruncated - minutes) * 60);

  if (seconds === 60) {
    seconds = 0;
    minutes++;
  }

  if (minutes === 60) {
    minutes = 0;
    degrees++;
  }

  const direction = isLatitude
    ? decimal >= 0
      ? "N"
      : "S"
    : decimal >= 0
      ? "E"
      : "W";

  // Pad degrees to 3 digits for longitude, 2 for latitude
  const degPad = isLatitude ? 2 : 3;
  const paddedDeg = String(degrees).padStart(degPad, "0");
  // Pad minutes and seconds to 2 digits
  const paddedMin = String(minutes).padStart(2, "0");
  const paddedSec = String(seconds).padStart(2, "0");

  return `${paddedDeg} ${paddedMin} ${paddedSec} ${direction}`;
}

export function formatLatLonDMS(lat, lon) {
  return `${decimalToDMS(lat, true)} / ${decimalToDMS(lon, false)}`;
}

export function calculateHeading(...args) {
  const data = _normalizeArgs(...args);

  if (!data) return NaN;
  const { lat1, lon1, lat2, lon2 } = data;

  // Convert degrees to radians
  const radLat1 = deg2rad(lat1);
  const radLat2 = deg2rad(lat2);
  const dLonRad = deg2rad(lon2 - lon1);

  const y = Math.sin(dLonRad) * Math.cos(radLat2);
  const x =
    Math.cos(radLat1) * Math.sin(radLat2) -
    Math.sin(radLat1) * Math.cos(radLat2) * Math.cos(dLonRad);

  // Convert to degrees and normalize to 0-360
  const bearing = ((Math.atan2(y, x) * 180) / Math.PI + 360) % 360;

  return Math.round(bearing);
}

export function calculateSpeed(pos1, pos2) {
  const data = _normalizeArgs(pos1, pos2);
  if (!data) return NaN;
  const { timestamp1, lat1, lon1, timestamp2, lat2, lon2 } = data;

  if ([timestamp1, timestamp2].some((v) => !v)) {
    return NaN;
  }

  const distanceKm = calculateDistance(lat1, lon1, lat2, lon2);
  if (distanceKm === 0) return 0;

  const distanceNm = distanceKm * 0.539957;

  const timeHours =
    (new Date(timestamp2).getTime() - new Date(timestamp1).getTime()) /
    (1000 * 60 * 60);

  if (timeHours <= 0) return NaN;

  const speedKnots = distanceNm / timeHours;
  return Math.round(speedKnots);
}

// Helper to normalize arguments for geospatial calculations
function _normalizeArgs(...args) {
  let lat1, lon1, lat2, lon2, timestamp1, timestamp2;

  // Case: 4 numbers (lat1, lon1, lat2, lon2)
  if (args.length === 4) {
    [lat1, lon1, lat2, lon2] = args;
  } else if (args.length === 2) {
    // Case: 2 positions (pos1, pos2)
    const [pos1, pos2] = args;

    if (Array.isArray(pos1) && Array.isArray(pos2)) {
      [timestamp1, lat1, lon1] = pos1;
      [timestamp2, lat2, lon2] = pos2;
    } else if (!defined(pos1) || !defined(pos2)) {
      return NaN;
    } else {
      lat1 = pos1.lat;
      lon1 = defined(pos1.lon) ? pos1.lon : pos1.lng;
      timestamp1 = pos1.timestamp;
      lat2 = pos2.lat;
      lon2 = defined(pos2.lon) ? pos2.lon : pos2.lng;
      timestamp2 = pos2.timestamp;
    }
  }

  return { lat1, lon1, lat2, lon2, timestamp1, timestamp2 };
}

function defined(a) {
  return a !== undefined && a !== null;
}

function deg2rad(deg) {
  return deg * (Math.PI / 180);
}
