export function calculateDistance(lat1, lon1, lat2, lon2) {
  // Haversine formula to calculate distance between two points
  const R = 6371; // Radius of the earth in km
  const dLat = deg2rad(lat2 - lat1);
  const dLon = deg2rad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(deg2rad(lat1)) *
      Math.cos(deg2rad(lat2)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return R * c; // Distance in km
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

export function calculateHeading(a, b, c, d) {
  let lat1, lon1, lat2, lon2;
  if (arguments.length === 1 && Array.isArray(a) && a.length >= 2) {
    // Positions array is newest-first; use the first two entries
    const [latest, _intermediate, previous] = a.slice(3);
    if (!previous) return null;
    lat1 = previous[1];
    lon1 = previous[2];
    lat2 = latest[1];
    lon2 = latest[2];
  } else if (arguments.length === 4) {
    lat1 = a;
    lon1 = b;
    lat2 = c;
    lon2 = d;
  } else {
    return null;
  }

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

function deg2rad(deg) {
  return deg * (Math.PI / 180);
}
