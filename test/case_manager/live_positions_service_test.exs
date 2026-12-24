defmodule CaseManager.LivePositionsServiceTest do
  use CaseManager.DataCase, async: false

  alias CaseManager.LivePositionsRepo
  alias CaseManager.LivePositions.{ADSBPosition, AISPosition}
  alias CaseManager.LivePositionsService
  import CaseManager.LivePositionsFixtures
  import CaseManager.ActorsFixtures
  import Mock

  setup do
    # Create test ships using fixtures
    ngo_ship =
      ais_ship_fixture(%{
        mmsi: 123_456_789,
        source: 1,
        source_id: 101,
        name: "NGO Ship 1",
        type: 30
      })

    non_ngo_ship =
      ais_ship_fixture(%{
        mmsi: 987_654_321,
        source: 1,
        source_id: 102,
        name: "Commercial Ship",
        type: 70
      })

    # Create NGO actor for the NGO ship
    actor_fixture(%{
      mmsi: "123456789",
      type: :ngo,
      name: "NGO Organization"
    })

    %{
      ngo_ship: ngo_ship,
      non_ngo_ship: non_ngo_ship
    }
  end

  defp start_service do
    pid = start_supervised!({LivePositionsService, subscribe_to_db?: false})
    :sys.get_state(pid)
    pid
  end

  defp notify_insert(%ADSBPosition{} = position) do
    send(LivePositionsService, {{ADSBPosition, :inserted}, notification_data(position)})
    :sys.get_state(LivePositionsService)
  end

  defp notify_insert(%AISPosition{} = position) do
    send(LivePositionsService, {{AISPosition, :inserted}, notification_data(position)})
    :sys.get_state(LivePositionsService)
  end

  defp notification_data(position) do
    {lon, lat} = position.pos_geo.coordinates

    position
    |> Map.from_struct()
    |> Map.put(:timestamp, DateTime.to_iso8601(position.timestamp))
    |> Map.put(:pos_geo, %{"coordinates" => [lon, lat]})
  end

  test "handles an ADSB insert notification" do
    start_service()

    now = DateTime.truncate(DateTime.utc_now(), :second)

    %ADSBPosition{
      icao: "TEST123",
      timestamp: now,
      source_id: 2,
      pos_geo: %Geo.Point{coordinates: {12.34, 56.78}, srid: 4326}
    }
    |> notify_insert()

    tracks = LivePositionsService.get_all_tracks()
    track = Enum.find(tracks, &(&1.id == "TEST123"))
    assert track != nil
    assert [[unix, 56.78, 12.34]] = track.positions
    assert unix == DateTime.to_unix(now)
  end

  test "a full snapshot waits for the service and returns every track" do
    start_service()

    %ADSBPosition{
      icao: "SNAP123",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      source_id: 2,
      pos_geo: %Geo.Point{coordinates: {12.34, 36.78}, srid: 4326}
    }
    |> notify_insert()

    assert {:ok, snapshot} = LivePositionsService.get_all_tracks_snapshot()
    assert Enum.any?(snapshot, &(&1.id == "SNAP123"))
    assert Enum.sort(snapshot) == Enum.sort(LivePositionsService.get_all_tracks())
  end

  for query <- [:list_recent_adsb_positions, :list_recent_ais_positions] do
    test "a snapshot stays incomplete when #{query} fails and recovers after a refresh" do
      mocks = [{unquote(query), fn -> raise "position query failed" end}]

      with_mock CaseManager.LivePositions, [:passthrough], mocks do
        start_service()
        assert {:error, :incomplete} = LivePositionsService.get_all_tracks_snapshot()
      end

      send(LivePositionsService, :refresh_data)
      assert {:ok, []} = LivePositionsService.get_all_tracks_snapshot()
    end
  end

  test "handles an AIS insert notification" do
    start_service()

    now = DateTime.truncate(DateTime.utc_now(), :second)

    %AISPosition{
      mmsi: 123_456_789,
      timestamp: now,
      source_id: 99,
      source: 1,
      pos_geo: %Geo.Point{coordinates: {9.87, 65.43}, srid: 4326},
      inside_target_area: 1,
      course: 270
    }
    |> notify_insert()

    [track] = LivePositionsService.get_all_tracks()
    assert track.id == 99
    unix_now = DateTime.to_unix(now)
    assert [[^unix_now, 65.43, 9.87]] = track.positions
  end

  test "ignores ADSBPosition with source_id = 0" do
    start_service()

    %ADSBPosition{
      icao: "IGNORED",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      source_id: 0,
      pos_geo: %Geo.Point{coordinates: {1.0, 2.0}, srid: 4326}
    }
    |> notify_insert()

    tracks = LivePositionsService.get_all_tracks()
    refute Enum.any?(tracks, &(&1.id == "IGNORED"))
  end

  test "ignores AISPosition if inside_target_area is 0" do
    start_service()

    %AISPosition{
      mmsi: 999_999_999,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      source_id: 123,
      pos_geo: %Geo.Point{coordinates: {4.56, 7.89}, srid: 4326},
      inside_target_area: 0,
      course: 90
    }
    |> notify_insert()

    refute Enum.any?(LivePositionsService.get_ais_tracks(), &(&1.ship_id == 123))
  end

  test "supervised restart reloads positions from DB" do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    %ADSBPosition{
      icao: "RESTART",
      timestamp: now,
      source_id: 2,
      pos_geo: %Geo.Point{coordinates: {12.34, 56.78}, srid: 4326}
    }
    |> LivePositionsRepo.insert!()

    supervisor =
      start_supervised!(%{
        id: :live_positions_test_supervisor,
        start:
          {Supervisor, :start_link,
           [[{LivePositionsService, subscribe_to_db?: false}], [strategy: :one_for_one]]}
      })

    pid = Process.whereis(LivePositionsService)
    :sys.get_state(pid)
    assert Enum.any?(LivePositionsService.get_all_tracks(), &(&1.id == "RESTART"))

    ref = Process.monitor(pid)
    assert :ok = Supervisor.terminate_child(supervisor, LivePositionsService)
    assert_receive {:DOWN, ^ref, :process, ^pid, :shutdown}

    assert {:ok, new_pid} = Supervisor.restart_child(supervisor, LivePositionsService)
    refute pid == new_pid
    :sys.get_state(new_pid)
    assert Enum.any?(LivePositionsService.get_all_tracks(), &(&1.id == "RESTART"))
  end

  test "loads the configured AIS history windows into the track cache", %{
    ngo_ship: ngo_ship,
    non_ngo_ship: non_ngo_ship
  } do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    ten_hours_ago = DateTime.add(now, -10, :hour)
    thirty_hours_ago = DateTime.add(now, -30, :hour)

    for {ship, timestamp, coordinates} <- [
          {non_ngo_ship, now, {12.0, 34.0}},
          {non_ngo_ship, ten_hours_ago, {13.0, 35.0}},
          {ngo_ship, now, {14.0, 36.0}},
          {ngo_ship, thirty_hours_ago, {15.0, 37.0}}
        ] do
      %AISPosition{
        mmsi: ship.mmsi,
        timestamp: timestamp,
        source_id: ship.source_id,
        source: ship.source,
        pos_geo: %Geo.Point{coordinates: coordinates, srid: 4326},
        inside_target_area: 1,
        course: 90
      }
      |> LivePositionsRepo.insert!()
    end

    start_service()

    tracks = Map.new(LivePositionsService.get_ais_tracks(), &{&1.id, &1})

    assert Enum.map(tracks[non_ngo_ship.source_id].positions, &hd/1) == [
             DateTime.to_unix(now),
             DateTime.to_unix(ten_hours_ago)
           ]

    assert Enum.map(tracks[ngo_ship.source_id].positions, &hd/1) == [
             DateTime.to_unix(now),
             DateTime.to_unix(thirty_hours_ago)
           ]
  end

  test "ignores positions with source_id 0" do
    start_service()

    %ADSBPosition{
      icao: "IGNORED0",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      source_id: 0,
      pos_geo: %Geo.Point{coordinates: {1.0, 2.0}, srid: 4326}
    }
    |> notify_insert()

    tracks = LivePositionsService.get_all_tracks()
    refute Enum.any?(tracks, &(&1.id == "IGNORED0"))
  end

  test "when position from fetcher is for new track, a full track is broadcast" do
    start_service()

    Phoenix.PubSub.subscribe(CaseManager.PubSub, "live_positions")

    # Ensure no track exists
    tracks_before = LivePositionsService.get_all_tracks()
    refute Enum.any?(tracks_before, &(&1.id == "NEWTRACK"))

    actor_fixture(%{icao: "00AA00", name: "Test Actor", type: :ngo})

    # Send position message for a NEW track via PubSub
    now = DateTime.to_unix(DateTime.utc_now())

    position_data1 = %{
      icao: "00AA00",
      lat: 1.23,
      lon: 4.56,
      timestamp: now
    }

    Phoenix.PubSub.broadcast(
      CaseManager.PubSub,
      "position_fetcher",
      {:positions_fetched, [position_data1]}
    )

    # Assert receipt of :track_update for the new track
    assert_receive {:track_update, track}, 500
    assert track.id == "00AA00"
    assert track.name == "Test Actor"
    assert length(track.positions) == 1

    # Send another position for the now EXISTING track
    position_data2 = %{
      icao: "00AA00",
      lat: 1.24,
      lon: 4.57,
      timestamp: now + 60
    }

    Phoenix.PubSub.broadcast(
      CaseManager.PubSub,
      "position_fetcher",
      {:positions_fetched, [position_data2]}
    )

    # Assert receipt of :position_update for the existing track, to confirm
    # that full tracks are not sent for every update.
    assert_receive {:positions_update, [position]}
    assert position.id == "00AA00"
    assert position.lat == 1.24
  end
end
