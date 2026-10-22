class EventBus extends EventTarget {
  on(type, listener) {
    this.addEventListener(type, listener);
  }

  off(type, listener) {
    this.removeEventListener(type, listener);
  }

  dispatch(type, detail, origin = null) {
    const detailWithOrigin = { ...(detail || {}), origin };
    console.log("dispatching", type, detailWithOrigin);
    this.dispatchEvent(new CustomEvent(type, { detail: detailWithOrigin }));
  }
}

export const eventBus = new EventBus();
