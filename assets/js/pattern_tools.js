export const PatternTools = {
  redColor: "#ed2211",
  applyMilitaryPattern: function (map) {
    // Create canvas pattern
    const canvas = document.createElement("canvas");
    const size = 100;
    canvas.width = size;
    canvas.height = size;
    const ctx = canvas.getContext("2d");

    ctx.strokeStyle = this.redColor;
    ctx.lineWidth = 1.5;

    // Draw diagonal lines
    for (let i = -size; i < size * 2; i += 10) {
      ctx.beginPath();
      ctx.moveTo(i, 0);
      ctx.lineTo(i + size, size);
      ctx.stroke();
    }

    // Convert canvas to data URL
    const patternUrl = canvas.toDataURL("image/png");

    // Add pattern to map
    map.loadImage(patternUrl, (error, image) => {
      if (error) throw error;

      if (!map.hasImage("military-pattern")) {
        // Add the loaded image to the style's sprite with the ID 'kitten'.
        map.addImage("military-pattern", image);
      }

      // Update military area layer with pattern
      if (map.getLayer("tunisiaMilArea")) {
        map.setPaintProperty(
          "tunisiaMilArea",
          "fill-pattern",
          "military-pattern",
        );
        map.setPaintProperty("tunisiaMilArea", "fill-opacity", 0.5);
        map.setPaintProperty(
          "tunisiaMilArea",
          "fill-outline-color",
          this.redColor,
        );
      }
    });
  },
};
