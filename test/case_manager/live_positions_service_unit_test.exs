defmodule CaseManager.LivePositionsServiceUnitTest do
  use ExUnit.Case, async: true

  describe "add_position" do
    setup do
      %{
        track: %{
          id: "TEST01",
          name: "Test Track",
          type: :aircraft,
          positions: [[~U[2025-07-03 10:00:00Z], 10.0, 20.0]],
          actor: nil
        }
      }
    end

    test "adds a new, more recent position to an existing track", %{track: track} do
      new_position = %{
        lat: 11.0,
        lon: 21.0,
        timestamp: ~U[2025-07-03 11:00:00Z],
        course: 95
      }

      {:update, updated_track} =
        CaseManager.LivePositionsService.add_position({:update, track}, new_position)

      assert length(updated_track.positions) == 2

      assert updated_track.positions == [
               [~U[2025-07-03 11:00:00Z], 11.0, 21.0],
               [~U[2025-07-03 10:00:00Z], 10.0, 20.0]
             ]
    end

    test "does not add a position with the same lat/lon as the last one", %{track: track} do
      # Note: timestamp is different, but lat/lon are the same
      duplicate_position = %{
        lat: 10.0,
        lon: 20.0,
        timestamp: ~U[2025-07-03 11:00:00Z],
        course: 90
      }

      {:skipped, updated_track} =
        CaseManager.LivePositionsService.add_position({:update, track}, duplicate_position)

      assert updated_track == track
      assert length(updated_track.positions) == 1
    end

    test "does not add a position with the same timestamp as the last one", %{track: track} do
      # Note: lat/lon are different, but timestamp is the same
      duplicate_position = %{
        lat: 11.0,
        lon: 21.0,
        timestamp: ~U[2025-07-03 10:00:00Z],
        course: 90
      }

      {:skipped, updated_track} =
        CaseManager.LivePositionsService.add_position({:update, track}, duplicate_position)

      assert updated_track == track
      assert length(updated_track.positions) == 1
    end

    test "adds a position to a track with no positions", %{track: track} do
      empty_track = %{track | positions: []}

      new_position = %{
        lat: 11.0,
        lon: 21.0,
        timestamp: ~U[2025-07-03 11:00:00Z],
        course: 95
      }

      {:update, updated_track} =
        CaseManager.LivePositionsService.add_position({:update, empty_track}, new_position)

      assert length(updated_track.positions) == 1
      assert hd(updated_track.positions) == [new_position.timestamp, 11.0, 21.0]
    end

    test "adds a position to a new track with no positions" do
      new_track = %{
        id: "NEW01",
        positions: []
      }

      new_position = %{
        lat: 11.0,
        lon: 21.0,
        timestamp: ~U[2025-07-03 11:00:00Z],
        course: 95
      }

      {:new, updated_track} =
        CaseManager.LivePositionsService.add_position({:new, new_track}, new_position)

      assert updated_track.id == "NEW01"
      assert length(updated_track.positions) == 1
      assert hd(updated_track.positions) == [new_position.timestamp, 11.0, 21.0]
    end

    test "ignores position older then the head", %{track: track} do
      older_position = %{
        lat: 9.0,
        lon: 19.0,
        timestamp: ~U[2025-07-03 09:00:00Z],
        course: 85
      }

      {:skipped, updated_track} =
        CaseManager.LivePositionsService.add_position({:update, track}, older_position)

      expected_positions = [
        [~U[2025-07-03 10:00:00Z], 10.0, 20.0]
      ]

      assert length(updated_track.positions) == 1
      assert updated_track.positions == expected_positions
    end
  end
end
