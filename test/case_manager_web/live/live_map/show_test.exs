defmodule CaseManagerWeb.LiveMap.ShowTest do
  use CaseManager.DataCase, async: false

  import Mock

  alias CaseManager.LivePositionsService
  alias CaseManagerWeb.LiveMap.Show

  test "forwards map updates for visible grids" do
    grid = LivePositionsService.get_grid_key(10.0, 20.0)
    position = %{id: "visible", grid: grid, lat: 10.0, lon: 20.0}
    outside = %{id: "outside", grid: "0,0"}
    track = %{id: "visible", positions: [[100, 10.0, 20.0]]}
    empty_track = %{id: "empty", positions: []}
    socket = map_socket(visible_grids: MapSet.new([grid]))

    assert {:noreply, visible_track} = Show.handle_info({:track_update, track}, socket)
    assert [["track_update", %{track: ^track}]] = push_events(visible_track)
    assert {:noreply, ^socket} = Show.handle_info({:track_update, empty_track}, socket)

    assert {:noreply, visible_position} = Show.handle_info({:position_update, position}, socket)
    assert [["position_update", ^position]] = push_events(visible_position)
    assert {:noreply, ^socket} = Show.handle_info({:position_update, outside}, socket)

    assert {:noreply, visible_batch} =
             Show.handle_info({:positions_update, [outside, position]}, socket)

    assert [["positions_update", %{positions: [^position]}]] = push_events(visible_batch)
    assert {:noreply, ^socket} = Show.handle_info({:positions_update, [outside]}, socket)
  end

  test "delivers a map tool result to the browser and reports task exits" do
    socket = map_socket()
    collection = %{"type" => "FeatureCollection", "features" => []}

    assert {:noreply, ready} =
             Show.handle_async({:map_tool, "example"}, {:ok, {:ok, collection}}, socket)

    assert [["map_tool_data", %{id: "example", geojson: ^collection}]] = push_events(ready)
    assert ready.assigns.flash["info"] =~ "ready"

    assert {:noreply, failed} =
             Show.handle_async({:map_tool, "example"}, {:exit, :timeout}, socket)

    assert failed.assigns.flash["error"] == "Map tool failed"
  end

  test "ignores unknown map tools and changes the action for registered tools" do
    socket = map_socket(map_tools: [%{id: "example", action: :example}])

    assert {:noreply, ^socket} =
             Show.handle_event("activate_tool", %{"tool" => "unknown"}, socket)

    assert {:noreply, ^socket} = Show.handle_info({:start_map_tool, "unknown", %{}}, socket)
    assert {:noreply, active} = Show.handle_event("activate_tool", %{"tool" => "example"}, socket)
    assert active.assigns.live_action == :example
  end

  test "refreshes map case data for recent creations and case updates" do
    socket = map_socket()
    recent = %{id: "recent-case", occurred_at: DateTime.utc_now()}
    old = %{id: "older-case", occurred_at: DateTime.add(recent.occurred_at, -8, :day)}

    assert {:noreply, created} = Show.handle_info({:case_created, recent}, socket)
    assert [["case_update", %{case_positions: []}]] = push_events(created)
    assert {:noreply, ^socket} = Show.handle_info({:case_created, old}, socket)

    assert {:noreply, updated} = Show.handle_info({:case_updated, old}, socket)
    assert [["case_update", %{case_positions: []}]] = push_events(updated)
  end

  @tag capture_log: true
  test "a case query failure does not interrupt the map update callback" do
    with_mock CaseManager.Cases, [:passthrough],
      list_current_cases: fn -> raise "query unavailable" end do
      record = %{id: "recent-case", occurred_at: DateTime.utc_now()}
      assert {:noreply, updated} = Show.handle_info({:case_updated, record}, map_socket())
      assert [["case_update", %{case_positions: []}]] = push_events(updated)
    end
  end

  test "serves a requested track and handles incomplete track requests" do
    start_supervised!({LivePositionsService, subscribe_to_db?: false})
    socket = map_socket()
    now = DateTime.to_unix(DateTime.utc_now())

    send(
      LivePositionsService,
      {:positions_fetched,
       [
         %{
           source_id: "ship-requested",
           lat: 32.0,
           lon: 12.0,
           timestamp: now
         }
       ]}
    )

    assert {:ok, [track]} = LivePositionsService.get_all_tracks_snapshot()
    assert {:noreply, found} = Show.handle_event("request_track", %{"id" => track.id}, socket)
    assert [["track_update", %{track: ^track}]] = push_events(found)

    assert {:noreply, ^socket} = Show.handle_event("request_track", %{"id" => "unknown"}, socket)
    assert {:noreply, ^socket} = Show.handle_event("request_track", %{}, socket)
    assert {:noreply, all} = Show.handle_event("request_tracks", %{}, socket)
    assert [["load_tracks", %{tracks: [^track]}]] = push_events(all)
  end

  test "forwards positions that lack a grid when filtering map updates" do
    socket = map_socket(visible_grids: MapSet.new())
    position = %{id: "no-grid", lat: 10.0, lon: 20.0}
    assert {:noreply, updated} = Show.handle_info({:position_update, position}, socket)
    assert [["position_update", ^position]] = push_events(updated)
  end

  test "shows map tool errors safely" do
    for {error, message} <- [
          {%{"detail" => "API error"}, "Map tool failed. API error"},
          {"Tool error", "Map tool failed. Tool error"},
          {%{"detail" => ["unexpected"]}, "Map tool failed"},
          {:request_failed, "Map tool failed"}
        ] do
      socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, flash: %{}}}

      assert {:noreply, socket} =
               Show.handle_async({:map_tool, "example"}, {:ok, {:error, error}}, socket)

      assert socket.assigns.flash["error"] == message
    end
  end

  test "answers a full tracks request with an empty snapshot after a successful load" do
    start_supervised!({LivePositionsService, subscribe_to_db?: false})
    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, flash: %{}}}

    assert {:noreply, socket} = Show.handle_event("request_full_tracks", %{}, socket)

    assert [["full_tracks_snapshot", %{tracks: []}]] =
             Phoenix.LiveView.Utils.get_push_events(socket)
  end

  test "answers a full tracks request with null when the service is unavailable" do
    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, flash: %{}}}

    assert {:noreply, socket} = Show.handle_event("request_full_tracks", %{}, socket)

    assert [["full_tracks_snapshot", %{tracks: nil}]] =
             Phoenix.LiveView.Utils.get_push_events(socket)
  end

  defp map_socket(assigns \\ []) do
    %Phoenix.LiveView.Socket{assigns: Enum.into(assigns, %{__changed__: %{}, flash: %{}})}
  end

  defp push_events(socket), do: Phoenix.LiveView.Utils.get_push_events(socket)
end
