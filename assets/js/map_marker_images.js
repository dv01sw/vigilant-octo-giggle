const shipPath = "M3,21L12,18L21,21L12,2";
const platformPath = "M17,4L17,8L18,8L18,10L17.64,10L21,23L18.93,23L18.37,20.83L12,17.15L5.63,20.83L5.07,23L3,23L6.36,10L6,10L6,8L7,8L7,4L6,4L6,3L12,1L18,3L18,4L17,4M7.28,14.43L6.33,18.12L10,16L7.28,14.43M15.57,10L8.43,10L7.8,12.42L12,14.85L16.2,12.42L15.57,10M17.67,18.12L16.72,14.43L14,16L17.67,18.12Z";
const airplanePath = "M 11.91,1.7 C 12.75,1.69 13.42,2.36 13.42,3.19 L 13.46,8.69 L 21.49,13.63 L 21.51,15.63 L 13.49,13.18 L 13.53,18.69 L 15.54,20.17 L 15.54,21.68 L 12.04,20.7 L 8.54,21.72 L 8.52,20.21 L 10.54,18.69 L 10.5,13.22 L 2.5,15.76 L 2.49,13.76 L 10.46,8.71 L 10.42,3.2 C 10.4,2.4 11.11,1.69 11.91,1.7 Z";

export const markerImages = (isDark) => ({
  triangle_yellow: { path: shipPath, color: "#ffee03" },
  triangle_light: { path: shipPath, color: "#f2f7b2" },
  "tower-fire": { path: platformPath, color: "#c3d8af" },
  airplane_orange: { path: airplanePath, color: "#f55f14" },
  airplane_blue: { path: airplanePath, color: isDark ? "#473af8" : "#1307b5" },
  airplane_grey: { path: airplanePath, color: isDark ? "#a0a0a0" : "#6b7280" },
});

export function addMarkerImages(map, isDark) {
  Object.entries(markerImages(isDark)).forEach(([name, { path, color }]) => {
    if (map.hasImage(name)) return;

    const canvas = document.createElement("canvas");
    canvas.width = 48;
    canvas.height = 48;
    const context = canvas.getContext("2d");
    context.scale(2, 2);
    context.fillStyle = color;
    context.fill(new Path2D(path));
    map.addImage(name, context.getImageData(0, 0, 48, 48), { pixelRatio: 2 });
  });
}
