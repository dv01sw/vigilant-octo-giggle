export class NotificationTools {
  constructor() {
    this.notification = document.createElement("div");
    this.notification.className =
      "fixed top-4 right-4 bg-blue-500 text-white px-4 py-2 rounded shadow-lg transform transition-opacity duration-300 opacity-0 z-50";
    this.notification.id = "map-notification";
    document.body.appendChild(this.notification);
  }

  show(message, duration = 1300) {
    this.notification.textContent = message;
    this.notification.classList.remove("opacity-0");
    this.notification.classList.remove("opacity-0", "pointer-events-none");

    setTimeout(() => {
      this.notification.classList.remove("opacity-100");
      this.notification.classList.add("opacity-0", "pointer-events-none");
    }, duration);
  }
}
