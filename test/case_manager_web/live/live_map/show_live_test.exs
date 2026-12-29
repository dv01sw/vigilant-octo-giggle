defmodule CaseManagerWeb.LiveMap.ShowLiveTest do
  use CaseManagerWeb.ConnCase, async: false

  import Mock
  import Phoenix.LiveViewTest

  setup :register_and_log_in_user

  test "fits the map under the header and marks the page for offline use", %{
    conn: conn,
    user: user
  } do
    document = conn |> get(~p"/live-map") |> html_response(200) |> LazyHTML.from_document()

    # The fullscreen layout makes the body exactly one viewport high (assets/css/app.css),
    # so the map fills the space under the header instead of a whole extra viewport.
    assert Enum.count(LazyHTML.query(document, "main[data-fullscreen-layout]")) == 1

    map = LazyHTML.query(document, "main[data-fullscreen-layout] .h-full #case-map")
    assert Enum.count(map) == 1

    assert Enum.empty?(LazyHTML.query(document, ".h-dvh"))

    assert LazyHTML.attribute(LazyHTML.query(document, "html"), "data-user-id") == [
             to_string(user.id)
           ]

    assert {:ok, _view, _html} = live(conn, ~p"/live-map")
  end

  test "renders the map across settings, marker, and playback routes", %{conn: conn} do
    for path <- [~p"/live-map/settings", ~p"/live-map/marker", ~p"/live-map/playback"] do
      assert {:ok, view, _html} = live(conn, path)
      assert has_element?(view, "#case-map")
    end
  end

  test "can change the requested map grids without a live positions service", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/live-map")

    render_hook(view, "set_visible_grids", %{"grids" => []})
    render_hook(view, "request_tracks", %{"grids" => []})
    assert_push_event(view, "load_tracks", %{tracks: []})
  end

  test "handles a request for a missing track when live positions are disabled", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/live-map")
    render_hook(view, "request_track", %{"id" => "unknown"})
    assert has_element?(view, "#case-map")
  end

  test "runs a registered map tool and pushes its result to the browser", %{conn: conn} do
    tool = CaseManager.Plugins.TestMapTool.descriptor()
    id = tool.id
    collection = %{"type" => "FeatureCollection", "features" => []}

    with_mock CaseManager.Plugins, [:passthrough], available_map_tools: fn -> [tool] end do
      {:ok, view, _html} = live(conn, ~p"/live-map")
      send(view.pid, {:start_map_tool, tool.id, %{"geojson" => collection}})
      render_async(view)
      assert_push_event(view, "map_tool_data", %{id: ^id, geojson: ^collection})
    end
  end
end
