class EventBus extends EventTarget {
  on(type, listener) {
    this.addEventListener(type, listener);
  }

  off(type, listener) {
    this.removeEventListener(type, listener);
  }

  dispatch(type, detail, origin = null) {
    const detailWithOrigin = { ...(detail || {}), origin };
    // console.log("dispatching", type, detailWithOrigin);
    this.dispatchEvent(new CustomEvent(type, { detail: detailWithOrigin }));
  }
}

export const eventBus = new EventBus();

// Listen for DOM events from Phoenix JS.dispatch and forward them to the eventBus
window.addEventListener("eventbus", (e) => {
  const { type, ...detail } = e.detail || {};
  if (type) {
    eventBus.dispatch(type, detail);
  }
});
