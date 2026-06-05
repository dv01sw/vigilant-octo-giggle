/** @jest-environment jsdom */

import { NotificationTools } from "../js/notification_tools.js";

describe("NotificationTools", () => {
  beforeEach(() => {
    document.body.innerHTML = "";
  });

  it("renders plain messages as text instead of HTML", () => {
    const tools = new NotificationTools();
    const notification = tools.show({
      message: `<img src=x onerror="alert('xss')">`,
      sticky: true,
      id: "plain-message",
    });

    const node = tools.notifications.get(notification);
    expect(node.querySelector("img")).toBeNull();
    expect(node.textContent).toContain(`<img src=x onerror="alert('xss')">`);
  });

  it("only renders HTML when explicitly allowed", () => {
    const tools = new NotificationTools();
    const notification = tools.show({
      message: "Press <kbd>ESC</kbd> to exit.",
      allowHtml: true,
      sticky: true,
      id: "html-message",
    });

    const node = tools.notifications.get(notification);
    expect(node.querySelector("kbd")).not.toBeNull();
  });
});
