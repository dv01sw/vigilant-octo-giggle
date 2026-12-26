defmodule CaseManager.LivePositionsServiceUnitTest do
  use CaseManager.DataCase, async: false
  alias CaseManager.LivePositionsService

  setup do
    unique_id = System.unique_integer([:positive])
    live_tracks_table = :"live_tracks_unit_test_#{unique_id}"
    grid_index_table = :"grid_index_unit_test_#{unique_id}"

    # Set persistent terms so the service picks it up via the helper functions
    :persistent_term.put({LivePositionsService, :live_tracks_table}, live_tracks_table)
    :persistent_term.put({LivePositionsService, :grid_index_table}, grid_index_table)

    # Create the ETS tables
    :ets.new(live_tracks_table, [:named_table, :set, :public])
    :ets.new(grid_index_table, [:named_table, :bag, :public])

    on_exit(fn ->
      # Cleanup tables
      if :ets.whereis(live_tracks_table) != :undefined, do: :ets.delete(live_tracks_table)
      if :ets.whereis(grid_index_table) != :undefined, do: :ets.delete(grid_index_table)

      # Cleanup persistent terms
      :persistent_term.erase({LivePositionsService, :live_tracks_table})
      :persistent_term.erase({LivePositionsService, :grid_index_table})
    end)

    :ok = Ecto.Adapters.SQL.Sandbox.checkout(CaseManager.Repo)

    %{live_tracks_table: live_tracks_table, grid_index_table: grid_index_table}
  end

  defp insert_track(track) do
    table = :persistent_term.get({LivePositionsService, :live_tracks_table}, :live_tracks)
    :ets.insert(table, {track.id, track})
  end

  defp get_track_from_ets(id) do
    table = :persistent_term.get({LivePositionsService, :live_tracks_table}, :live_tracks)

    case :ets.lookup(table, id) do
      [{^id, track}] -> track
      _ -> nil
    end
  end

  describe "track queries" do
    test "keeps a previously matched track when processing its next observation" do
      existing = %{id: "matched", positions: [[100, 1.0, 2.0]]}

      assert LivePositionsService.retrieve_track(existing, "original-source", []) ==
               {:update, existing}
    end

    test "looks up individual tracks and lists them by vessel or aircraft type" do
      aircraft = %{id: "AIR01", type: :aircraft, positions: [[10, 1.0, 1.0]]}
      vessel = %{id: "VES01", type: :ship, positions: [[11, 2.0, 2.0]]}
      insert_track(aircraft)
      insert_track(vessel)

      assert LivePositionsService.get_track_by_id(aircraft.id) == aircraft
      assert LivePositionsService.get_track_by_id("missing") == nil
      assert LivePositionsService.get_adsb_tracks() == [aircraft]
      assert LivePositionsService.get_ais_tracks() == [vessel]
    end

    test "returns each track once when it is indexed by multiple requested grids", %{
      grid_index_table: table
    } do
      track = %{id: "AIR01", type: :aircraft, positions: [[10, 1.0, 1.0]]}
      insert_track(track)
      :ets.insert(table, [{"first", track.id}, {"second", track.id}, {"first", "missing"}])

      assert LivePositionsService.get_tracks_in_grid("first") == [track]
      assert LivePositionsService.get_tracks_in_grids(["first", "second", "unknown"]) == [track]
      assert LivePositionsService.get_tracks_in_grids([]) == []
    end
  end

  describe "timestamp and history filtering" do
    test "parse_ts handles invalid timestamps" do
      ExUnit.CaptureLog.capture_log(fn ->
        assert LivePositionsService.parse_ts("invalid") == nil
      end)

      assert LivePositionsService.parse_ts("2025-01-01T00:00:00") == 1_735_689_600
    end

    test "integer timestamps already represent epoch seconds" do
      assert LivePositionsService.parse_ts(1_735_689_600) == 1_735_689_600
    end

    test "filter_positions removes old positions" do
      cutoff = 1_000_000
      track_map = %{id: "test_track", type: :aircraft, positions: []}
      positions = [[cutoff + 100, 1.0, 1.0], [cutoff - 100, 2.0, 2.0]]

      LivePositionsService.filter_and_store_positions(positions, cutoff, track_map)

      assert get_track_from_ets("test_track").positions == [[cutoff + 100, 1.0, 1.0]]
    end

    test "downsamples a straight aircraft segment but keeps the turn" do
      track = %{id: "flight-path", type: :aircraft, positions: []}

      positions = [
        [100, 0.0, 0.0],
        [98, 0.0, 0.05],
        [90, 0.0, 0.1],
        [80, 0.0, 0.2],
        [70, 0.1, 0.2]
      ]

      LivePositionsService.filter_and_store_positions(positions, 60, track)

      assert get_track_from_ets("flight-path").positions ==
               [[100, 0.0, 0.0], [80, 0.0, 0.2], [70, 0.1, 0.2]]
    end

    test "keeps densely spaced ship positions and removes the track when all expire" do
      track = %{id: "ship-path", type: :ship, positions: []}
      positions = [[101, 2.0, 2.0], [100, 1.0, 1.0]]

      LivePositionsService.filter_and_store_positions(positions, 100, track)
      assert get_track_from_ets("ship-path").positions == positions

      LivePositionsService.filter_and_store_positions(positions, 102, track)
      assert get_track_from_ets("ship-path") == nil
    end
  end

  describe "add_position" do
    setup do
      %{
        track: %{
          id: "TEST01",
          name: "Test Track",
          type: :aircraft,
          positions: [[1_751_478_551, 10.0, 20.0]],
          actor: nil
        }
      }
    end

    test "adds a new, more recent position to an existing track", %{track: track} do
      new_position = %{
        lat: 11.0,
        lon: 21.0,
        timestamp: 1_751_478_600
      }

      {:update, updated_track} =
        LivePositionsService.add_position({:update, track}, new_position)

      assert length(updated_track.positions) == 2

      assert updated_track.positions == [
               [1_751_478_600, 11.0, 21.0],
               [1_751_478_551, 10.0, 20.0]
             ]
    end

    test "does not add a position with the same lat/lon as the last one", %{track: track} do
      duplicate_position = %{
        lat: 10.0,
        lon: 20.0,
        timestamp: 1_751_478_600
      }

      {:skipped, updated_track} =
        LivePositionsService.add_position({:update, track}, duplicate_position)

      assert updated_track == track
      assert length(updated_track.positions) == 1
    end

    test "does not add a position with the same timestamp as the last one", %{track: track} do
      duplicate_position = %{
        lat: 11.0,
        lon: 21.0,
        timestamp: 1_751_478_551
      }

      {:skipped, updated_track} =
        LivePositionsService.add_position({:update, track}, duplicate_position)

      assert updated_track == track
      assert length(updated_track.positions) == 1
    end

    test "adds a position to a track with no positions", %{track: track} do
      empty_track = %{track | positions: []}

      new_position = %{
        lat: 11.0,
        lon: 21.0,
        timestamp: 1_751_478_600
      }

      {:update, updated_track} =
        LivePositionsService.add_position({:update, empty_track}, new_position)

      assert length(updated_track.positions) == 1
      assert hd(updated_track.positions) == [1_751_478_600, 11.0, 21.0]
    end

    test "adds a position to a new track with no positions" do
      new_track = %{
        id: "NEW01",
        positions: []
      }

      new_position = %{
        lat: 11.0,
        lon: 21.0,
        timestamp: 1_751_478_600
      }

      {:new, updated_track} =
        LivePositionsService.add_position({:new, new_track}, new_position)

      assert updated_track.id == "NEW01"
      assert length(updated_track.positions) == 1
      assert hd(updated_track.positions) == [1_751_478_600, 11.0, 21.0]
    end

    test "ignores position older then the head", %{track: track} do
      older_position = %{
        lat: 9.0,
        lon: 19.0,
        timestamp: 1_751_478_500
      }

      {:skipped, updated_track} =
        LivePositionsService.add_position({:update, track}, older_position)

      assert length(updated_track.positions) == 1
      assert updated_track.positions == [[1_751_478_551, 10.0, 20.0]]
    end
  end

  describe "retrieve_track" do
    test "creates a new track if not existing" do
      {op, track} = LivePositionsService.retrieve_track(nil, "NEWBIE", is_iridium: false)

      assert op == :new
      assert track.id == "NEWBIE"
    end

    test "returns existing track" do
      existing_track = %{
        id: "EXISTING",
        type: :aircraft,
        positions: [],
        actor: "other",
        name: "Existing Track"
      }

      insert_track(existing_track)

      {op, track} = LivePositionsService.retrieve_track(nil, "EXISTING", is_iridium: false)

      assert op == :update
      assert track == existing_track
    end
  end
end
