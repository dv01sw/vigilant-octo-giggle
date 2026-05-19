const HIDDEN_CLASS = "hidden";
const FLEX_CLASS = "flex";
const NO_SCROLL_CLASS = "overflow-hidden";

export const AttachmentLightbox = {
  mounted() {
    this.triggers = Array.from(
      document.querySelectorAll(
        `[data-lightbox-trigger][data-lightbox-group="${this.el.id}"]`,
      ),
    );

    this.backdrop = this.el.querySelector("[data-lightbox-backdrop]");
    this.image = this.el.querySelector("[data-lightbox-image]");
    this.filename = this.el.querySelector("[data-lightbox-filename]");
    this.counter = this.el.querySelector("[data-lightbox-counter]");
    this.prevButton = this.el.querySelector("[data-lightbox-prev]");
    this.nextButton = this.el.querySelector("[data-lightbox-next]");
    this.closeButton = this.el.querySelector("[data-lightbox-close]");
    this.currentIndex = 0;

    this.onTriggerClick = (event) => {
      event.preventDefault();

      let index = Number.parseInt(event.currentTarget.dataset.lightboxIndex, 10);
      this.open(Number.isNaN(index) ? 0 : index);
    };

    this.onKeyDown = (event) => {
      if (this.backdrop.classList.contains(HIDDEN_CLASS)) {
        return;
      }

      if (event.key === "Escape") {
        event.preventDefault();
        this.close();
      } else if (event.key === "ArrowLeft") {
        event.preventDefault();
        this.showPrevious();
      } else if (event.key === "ArrowRight") {
        event.preventDefault();
        this.showNext();
      }
    };

    this.onBackdropClick = (event) => {
      if (event.target === this.backdrop) {
        this.close();
      }
    };

    this.triggers.forEach((trigger) =>
      trigger.addEventListener("click", this.onTriggerClick),
    );

    this.closeButton?.addEventListener("click", () => this.close());
    this.prevButton?.addEventListener("click", () => this.showPrevious());
    this.nextButton?.addEventListener("click", () => this.showNext());
    this.backdrop?.addEventListener("click", this.onBackdropClick);
    window.addEventListener("keydown", this.onKeyDown);
  },

  destroyed() {
    this.triggers.forEach((trigger) =>
      trigger.removeEventListener("click", this.onTriggerClick),
    );

    this.backdrop?.removeEventListener("click", this.onBackdropClick);
    window.removeEventListener("keydown", this.onKeyDown);
    document.body.classList.remove(NO_SCROLL_CLASS);
  },

  open(index) {
    this.currentIndex = index;
    this.renderCurrentImage();
    this.backdrop.classList.remove(HIDDEN_CLASS);
    this.backdrop.classList.add(FLEX_CLASS);
    document.body.classList.add(NO_SCROLL_CLASS);
  },

  close() {
    this.backdrop.classList.add(HIDDEN_CLASS);
    this.backdrop.classList.remove(FLEX_CLASS);
    document.body.classList.remove(NO_SCROLL_CLASS);
  },

  showPrevious() {
    if (this.triggers.length <= 1) {
      return;
    }

    this.currentIndex =
      (this.currentIndex - 1 + this.triggers.length) % this.triggers.length;

    this.renderCurrentImage();
  },

  showNext() {
    if (this.triggers.length <= 1) {
      return;
    }

    this.currentIndex = (this.currentIndex + 1) % this.triggers.length;
    this.renderCurrentImage();
  },

  renderCurrentImage() {
    let trigger = this.triggers[this.currentIndex];

    if (!trigger) {
      return;
    }

    let image = trigger.querySelector("img");
    let fullSizeUrl = trigger.getAttribute("href");
    let filename =
      trigger.parentElement
        .querySelector("[data-lightbox-filename-source]")
        ?.textContent?.trim() || "";

    this.image.src = fullSizeUrl;
    this.image.alt = image?.alt || filename;
    this.filename.href = fullSizeUrl;
    this.filename.textContent = filename;

    if (this.counter) {
      this.counter.textContent = `${this.currentIndex + 1} / ${this.triggers.length}`;
    }
  },
};
