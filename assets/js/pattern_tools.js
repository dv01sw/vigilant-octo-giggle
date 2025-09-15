export const PatternTools = {
  redColor: "#ed2211",
  createMilitaryPattern: function (map) {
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
      // Add the loaded image to the style's sprite with the ID 'kitten'.
      map.addImage("military-pattern", image);
    });

    return patternUrl;
  },

  applyMilitaryPattern: function (map) {
    this.createMilitaryPattern(map);

    // Update military area layer with pattern
    if (map.getLayer("tunisiaMilArea.json")) {
      map.setPaintProperty(
        "tunisiaMilArea.json",
        "fill-pattern",
        "military-pattern"
      );
      map.setPaintProperty("tunisiaMilArea.json", "fill-opacity", 0.5);
      map.setPaintProperty(
        "tunisiaMilArea.json",
        "fill-outline-color",
        this.redColor
      );
    }
  },
};
