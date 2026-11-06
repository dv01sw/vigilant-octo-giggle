/** @jest-environment jsdom */

describe("plugin background settings", () => {
  beforeEach(() => {
    localStorage.clear();
    jest.resetModules();
  });

  it("persists visibility across reloads and repeated map mounts", () => {
    const layers = [{ id: "extra-layer", default_visible: false }];
    const { settingsProvider } = require("../js/settings_provider.js");
    settingsProvider.registerBackgroundLayers(layers);
    settingsProvider.set("visibility.background.extra-layer", true);
    settingsProvider.registerBackgroundLayers(layers);
    expect(settingsProvider.get().visibility.background["extra-layer"]).toBe(true);

    jest.resetModules();
    const reloaded = require("../js/settings_provider.js").settingsProvider;
    reloaded.registerBackgroundLayers(layers);
    expect(reloaded.get().visibility.background["extra-layer"]).toBe(true);
  });
});
