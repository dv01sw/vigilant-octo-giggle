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

  describe "average_distance_over_time" do
    test "average_distance_over_time with aligned tracks" do
      positions1 = [
        [1_735_689_660, 10.1, 10.1],
        [1_735_689_600, 10.0, 10.0]
      ]

      positions2 = [
        [1_735_689_660, 10.1, 10.1],
        [1_735_689_600, 10.0, 10.0]
      ]

      # distance should be 0
      assert CaseManager.LivePositionsService.average_distance_over_time(positions1, positions2) ==
               0.0

      positions3 = [
        [1_735_689_720, 34.502, 15.502],
        [1_735_689_660, 34.501, 15.501],
        [1_735_689_600, 34.5, 15.5]
      ]

      positions4 = [
        [1_735_689_720, 34.5021, 15.5021],
        [1_735_689_660, 34.5011, 15.5011],
        [1_735_689_600, 34.5001, 15.5001]
      ]

      distance =
        CaseManager.LivePositionsService.average_distance_over_time(positions3, positions4)

      assert_in_delta distance, 0.014, 0.001
    end

    test "average_distance_over_time with gaps" do
      # pos2 has a gap
      positions1 = [
        [1_735_689_720, 10.2, 10.2],
        [1_735_689_660, 10.1, 10.1],
        [1_735_689_600, 10.0, 10.0]
      ]

      positions2 = [
        [1_735_689_720, 10.2, 10.2],
        # no 00:01:00 point
        [1_735_689_600, 10.0, 10.0]
      ]

      # shorter is pos2.
      # for pos2[0], closest in pos1 is pos1[0] (dist 0)
      # for pos2[1], closest in pos1 is pos1[2] (dist 0)
      # avg is 0
      assert CaseManager.LivePositionsService.average_distance_over_time(positions1, positions2) ==
               0.0
    end

    test "average_distance_over_time with irregular, overlapping tracks" do
      # Track 1: longer, regular intervals
      positions1 = [
        [1_735_689_900, 10.5, 10.5],
        [1_735_689_840, 10.4, 10.4],
        [1_735_689_780, 10.3, 10.3],
        [1_735_689_720, 10.2, 10.2],
        [1_735_689_660, 10.1, 10.1],
        [1_735_689_600, 10.0, 10.0]
      ]

      # Track 2: shorter, irregular intervals, joins later
      positions2 = [
        [1_735_689_900, 10.51, 10.51],
        [1_735_689_780, 10.31, 10.31],
        [1_735_689_720, 10.21, 10.21]
      ]

      distance =
        CaseManager.LivePositionsService.average_distance_over_time(positions1, positions2)

      assert_in_delta distance, 1.55, 0.01
    end
  end

end
