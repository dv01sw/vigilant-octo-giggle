defmodule CaseManager.LivePositionsPolicyTest do
  use CaseManager.DataCase, async: false

  import Mock

  alias CaseManager.LivePositionsService

  test "a position policy can rename and index a track, and clean it on refresh" do
    with_mock CaseManager.Plugins, [:passthrough], live_positions_policy: fn -> __MODULE__ end do
      service = start_supervised!({LivePositionsService, subscribe_to_db?: false})
      Phoenix.PubSub.subscribe(CaseManager.PubSub, "live_positions")
      now = DateTime.to_unix(DateTime.utc_now())

      send(
        service,
        {:positions_fetched, [%{icao: "POLICY01", lat: 5.0, lon: 12.0, timestamp: now}]}
      )

      assert_receive {:track_update, %{id: "PUBLIC01", name: "Policy aircraft"}}
      assert LivePositionsService.get_track_by_id("POLICY01") == nil
      grid = LivePositionsService.get_grid_key(5.0, 12.0)
      assert [%{id: "PUBLIC01"}] = LivePositionsService.get_tracks_in_grid(grid)

      send(service, :refresh_data)
      assert {:ok, []} = LivePositionsService.get_all_tracks_snapshot()
      assert LivePositionsService.get_tracks_in_grid(grid) == []
    end
  end

  def decorate_track(track, _context), do: %{track | name: "Policy aircraft"}

  def handle_event(%{mode: :incoming, icao: "POLICY01"}, access) do
    source = access.lookup.("POLICY01")
    access.remove.("POLICY01")
    public = %{source | id: "PUBLIC01"}
    access.upsert.(public)
    access.index.(public)
    public
  end

  def handle_event(_event, _access), do: :noop

  def clean_positions(positions) do
    Enum.reject(positions, fn [_timestamp, latitude, _longitude] -> latitude == 5.0 end)
  end
end
