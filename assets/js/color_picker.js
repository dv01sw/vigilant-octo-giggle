class ColorPicker extends HTMLElement {
  connectedCallback() {
    this.inputId = this.getAttribute("for");
    if (!this.inputId) {
      console.error("ColorPicker requires a 'for' attribute.");
      return;
    }
    this.input = document.getElementById(this.inputId);
    this.colors = this.generateLCHColors();
    this.selectedSwatch = null;
    this.render();
  }

  generateLCHColors() {
    const colors = [];
    // Using oklch() for perceptually uniform colors.
    // l (lightness) from 0-1, c (chroma) from 0-0.5, h (hue) from 0-360
    const numHues = 11;
    const brightLightness = 0.8;
    const darkLightness = 0.62;
    const brightChroma = 0.23;
    const darkChroma = 0.15;

    // 11 bright variants
    for (let i = 0; i < numHues; i++) {
      const h = (i * 360) / numHues;
      colors.push(`oklch(${brightLightness * 100}% ${brightChroma} ${h})`);
    }

    // 11 dark variants
    for (let i = 0; i < numHues; i++) {
      const h = (i * 360) / numHues;
      colors.push(`oklch(${darkLightness * 100}% ${darkChroma} ${h})`);
    }

    return colors;
  }

  render() {
    this.innerHTML = "";
    this.className = "mt-1 flex flex-wrap gap-2";
    this.colors.forEach((color) => {
      const swatch = document.createElement("div");
      swatch.className =
        "w-6 h-6 rounded-full cursor-pointer border-2 border-transparent hover:border-gray-500";
      swatch.style.backgroundColor = color;
      swatch.dataset.color = color;

      swatch.addEventListener("click", () => {
        if (this.selectedSwatch) {
          this.selectedSwatch.classList.remove(
            "ring-2",
            "ring-offset-2",
            "ring-blue-500",
          );
        }
        swatch.classList.add("ring-2", "ring-offset-2", "ring-blue-500");
        this.selectedSwatch = swatch;
        this.input.value = color;
      });
      this.appendChild(swatch);
    });
    // Select first color by default
    if (this.firstChild) {
      this.firstChild.click();
    }
  }

  setColor(colorString) {
    const swatch = Array.from(this.children).find(
      (child) => child.dataset.color === colorString,
    );
    if (swatch) {
      swatch.click();
    } else {
      if (this.selectedSwatch) {
        this.selectedSwatch.classList.remove(
          "ring-2",
          "ring-offset-2",
          "ring-blue-500",
        );
        this.selectedSwatch = null;
      }
      this.input.value = colorString;
    }
  }
}

customElements.define("color-picker", ColorPicker);
