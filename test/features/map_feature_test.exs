defmodule CaseManagerWeb.MapFeatureTest do
  use ExUnit.Case, async: false
  use Wallaby.Feature

  @moduletag :feature
  @moduletag :livemap_feature
  @moduletag :requires_wallaby

  import CaseManager.AccountsFixtures
  alias Wallaby.Query

  setup do
    # Ensure LivePositionsService is running
    start_link_supervised!(Datasources.LivePositionsSupervisor)

    user = user_fixture(%{role: :admin})
    {:ok, user: user}
  end

  def login(session, user) do
    session
    |> visit("/users/log-in")
    |> fill_in(Query.text_field("Email"), with: user.email)
    |> fill_in(Query.text_field("Password"), with: "hello world! 11")

    # Ensure the value is set before clicking
    Process.sleep(100)

    session
    |> click(Query.button("Log in and stay logged in"))
  end

  feature "map loads and basic interactivity works", %{session: session, user: user} do
    session = login(session, user)

    session
    |> visit("/live-map")
    |> assert_has(Query.css("#case-map"))
    |> refute_has(Query.css("#case-map canvas.mapboxgl-canvas"))
    # The map fills the space under the header without a page scrollbar.
    |> execute_script(
      "return [document.documentElement.scrollHeight - window.innerHeight, document.getElementById('case-map').getBoundingClientRect().height]",
      fn [overflow, map_height] ->
        assert overflow <= 0
        assert map_height > 0
      end
    )
    |> execute_script(
      "return performance.getEntriesByType('resource').filter(entry => new URL(entry.name).hostname.endsWith('mapbox.com')).map(entry => entry.name)",
      fn requests -> assert requests == [] end
    )

    session
    |> refute_has(Query.css("#place-marker-window:not(.hidden)"))
    |> refute_has(Query.css("#settings-window-container:not(.hidden)"))

    # Open Marker Window
    session
    |> click(Query.css("#add-marker-btn"))
    |> assert_has(Query.css("#place-marker-window:not(.hidden)"))
    # The active class is dynamic, check for the blue background
    |> assert_has(Query.css("#add-marker-btn.bg-blue-600"))

    # Open Settings Window (should hide Marker window via toolStateManager)
    session
    |> click(Query.css("#settings-btn"))
    |> assert_has(Query.css("#settings-window-container:not(.hidden)"))
    |> refute_has(Query.css("#place-marker-window:not(.hidden)"))
    |> assert_has(Query.css("#settings-btn.bg-blue-600"))
    |> refute_has(Query.css("#add-marker-btn.bg-blue-600"))

    # Close windows via toolStateManager.
    session
    |> click(Query.css("#settings-done-btn"))
    |> refute_has(Query.css("#settings-window-container:not(.hidden)"))
  end

  feature "navigating to sub-routes opens corresponding windows", %{session: session, user: user} do
    session
    |> login(user)

    # Marker route
    session
    |> visit("/live-map/marker")
    |> assert_has(Query.css("#place-marker-window:not(.hidden)"))
    |> assert_has(Query.css("#add-marker-btn.bg-blue-600"))

    # Settings route
    session
    |> visit("/live-map/settings")
    |> assert_has(Query.css("#settings-window-container:not(.hidden)"))
    |> refute_has(Query.css("#place-marker-window:not(.hidden)"))
    |> assert_has(Query.css("#settings-btn.bg-blue-600"))
    |> assert_has(Query.css("#add-marker-btn.bg-lime-600"))

    # Playback route
    session
    |> visit("/live-map/playback")
    |> assert_has(Query.css("#playback-container:not(.hidden)"))
    |> assert_has(Query.css("#playback-toggle-btn.bg-blue-600"))
  end

  feature "coordinate parser provides suggestions", %{session: session, user: user} do
    session
    |> login(user)
    |> visit("/live-map")
    |> click(Query.css("#add-marker-btn"))
    |> fill_in(Query.css("#marker-coords"), with: "33 13 12 12")
    # Wait for parser to react and suggestions to be rendered
    |> assert_has(Query.css("#parser-suggestions label", text: "DD (WGS84)"))
  end

  feature "coordinate display updates on mouse move", %{session: session, user: user} do
    session
    |> login(user)
    |> visit("/live-map")
    |> assert_has(Query.css("#coordinates-text", text: "0, 0"))

    # The Wallaby asset bundle substitutes Mapbox, so dispatch the event directly.
    session
    |> execute_script(
      "window.eventBus.dispatch('map:mousemove', { lngLat: { lat: 35.123, lng: 15.456 } })"
    )

    # We check that it's no longer 0, 0
    session
    |> assert_has(Query.css("#coordinates-text", text: "35.1230"))
  end

  feature "import/export menu buttons emit correct events", %{session: session, user: user} do
    session
    |> login(user)
    |> visit("/live-map")
    |> click(Query.css("#import-export-btn"))
    |> assert_has(Query.css("#import-export-menu:not(.hidden)"))
    |> execute_script("""
      window.__captured_events = [];
      window.confirm = () => true; // Mock confirm to avoid blocking
      const events = ['markers:import', 'fpl:import', 'markers:export', 'markers:remove_all'];
      events.forEach(type => {
        window.eventBus.on(type, (e) => window.__captured_events.push(type));
      });
    """)

    # Click each button and verify event capture
    session |> click(Query.css("#import-btn"))
    session |> click(Query.css("#import-fpl-btn"))
    session |> click(Query.css("#export-btn"))
    session |> click(Query.css("#remove-all-markers-btn"))

    # Verify captured events using a callback to get the value from the browser
    session
    |> execute_script("return window.__captured_events", fn captured ->
      assert "markers:import" in captured
      assert "fpl:import" in captured
      assert "markers:export" in captured
      assert "markers:remove_all" in captured
    end)
  end
end
