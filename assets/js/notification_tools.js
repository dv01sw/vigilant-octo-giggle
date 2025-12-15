import { eventBus } from "./event_bus.js";

export class NotificationTools {
  constructor() {
    this.notificationContainer = document.createElement("div");
    this.notificationContainer.className =
      "fixed top-4 right-4 z-50 flex flex-col items-end space-y-2";
    document.body.appendChild(this.notificationContainer);
    this.notifications = new Map();

    eventBus.on("notification:show", (e) => this.show(e.detail));
    eventBus.on("notification:hide", (e) => this.hide(e.detail.id));
  }

  show({ message, duration = 2000, sticky = false, id = null }) {
    if (sticky && !id) {
      console.error("Sticky notifications require an ID.");
      return;
    }
    if (id && this.notifications.has(id)) {
      return; // Avoid showing duplicate sticky notifications
    }

    const notificationId = id || `notif-${Date.now()}-${Math.random()}`;
    const notification = document.createElement("div");
    notification.className =
      "alert alert-info text-white px-4 py-2 rounded shadow-lg transform transition-all duration-300 opacity-0 translate-x-full flex items-center";
    notification.innerHTML = message;

    if (sticky) {
      const closeButton = document.createElement("button");
      closeButton.className = "ml-4 text-white hover:text-gray-200";
      closeButton.innerHTML = "&times;";
      closeButton.onclick = () => this.hide(notificationId);
      notification.appendChild(closeButton);
    }

    this.notificationContainer.appendChild(notification);
    this.notifications.set(notificationId, notification);

    // Animate in
    setTimeout(() => {
      notification.classList.remove("opacity-0", "translate-x-full");
    }, 10);

    if (!sticky) {
      setTimeout(() => {
        this.hide(notificationId);
      }, duration);
    }
    return notificationId;
  }

  hide(id) {
    const notification = this.notifications.get(id);
    if (notification) {
      notification.classList.add("opacity-0", "translate-x-full");
      setTimeout(() => {
        notification.remove();
        this.notifications.delete(id);
      }, 300);
    }
  }
}
