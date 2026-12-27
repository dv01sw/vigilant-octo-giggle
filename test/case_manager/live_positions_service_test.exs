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

  test "broadcasts a subsequent position once and ignores a duplicate notification" do
    start_service()
    Phoenix.PubSub.subscribe(CaseManager.PubSub, "live_positions")
    now = DateTime.utc_now(:second)

    original = %ADSBPosition{
      icao: "UPDATE01",
      timestamp: DateTime.add(now, -30, :second),
      source_id: 2,
      pos_geo: %Geo.Point{coordinates: {12.0, 56.0}, srid: 4326}
    }

    notify_insert(original)
    assert_receive {:track_update, %{id: "UPDATE01"}}

    update = %{original | timestamp: now, pos_geo: %Geo.Point{coordinates: {13.0, 57.0}}}
    notify_insert(update)
    assert_receive {:position_update, %{id: "UPDATE01", lat: 57.0, lon: 13.0}}

    notify_insert(update)
    refute_received {:position_update, %{id: "UPDATE01"}}

    assert %{positions: [[_, 57.0, 13.0], [_, 56.0, 12.0]]} =
             LivePositionsService.get_track_by_id("UPDATE01")
  end

  test "an unrecognized message leaves the loaded snapshot available" do
    service = start_service()
    send(service, :unrecognized_message)
    assert {:ok, []} = LivePositionsService.get_all_tracks_snapshot()
  end

  test "can start with default subscriptions when the database watcher is absent" do
    refute Process.whereis(EctoWatch)
    start_supervised!(LivePositionsService)
    assert {:ok, []} = LivePositionsService.get_all_tracks_snapshot()
  end

  test "does not add daily batch notifications to the live cache" do
    start_service()

    %ADSBPosition{
      icao: "BATCH01",
      timestamp: DateTime.utc_now(:second),
      source_id: 4,
      pos_geo: %Geo.Point{coordinates: {12.34, 56.78}, srid: 4326}
    }
    |> notify_insert()

    assert LivePositionsService.get_track_by_id("BATCH01") == nil
  end

  test "clearing tracks also clears their grid membership and invalidates the snapshot" do
    start_service()

    %ADSBPosition{
      icao: "CLEAR01",
      timestamp: DateTime.utc_now(:second),
      source_id: 2,
      pos_geo: %Geo.Point{coordinates: {12.34, 56.78}, srid: 4326}
    }
    |> notify_insert()

    grid = LivePositionsService.get_grid_key(56.78, 12.34)
    assert [%{id: "CLEAR01"}] = LivePositionsService.get_tracks_in_grid(grid)

    assert :ok = LivePositionsService.clear_tracks()
    assert LivePositionsService.get_all_tracks() == []
    assert LivePositionsService.get_tracks_in_grid(grid) == []
    assert LivePositionsService.get_all_tracks_snapshot() == {:error, :incomplete}
  end

  test "uses the source ID for an unnamed ship and keeps its supplied name otherwise" do
    pid = start_service()
    now = DateTime.to_unix(DateTime.utc_now())

    unnamed = %{source_id: "ship-without-name", lat: 1.0, lon: 2.0, timestamp: now}
    named = %{source_id: "named-ship", name: "Research Ship", lat: 3.0, lon: 4.0, timestamp: now}
    send(pid, {:positions_fetched, [unnamed, named]})

    assert {:ok, tracks} = LivePositionsService.get_all_tracks_snapshot()
    names = Map.new(tracks, &{&1.id, &1.name})
    assert names["ship-without-name"] == "ship-without-name"
    assert names["named-ship"] == "Research Ship"
  end

  test "refresh retains live-only data and merges database history into an existing track" do
    pid = start_service()
    now = DateTime.utc_now(:second)
    older = DateTime.add(now, -60, :second)

    adsb_position_fixture(%{
      icao: "MERGE1",
      timestamp: older,
      source_id: 2,
      pos_geo: %Geo.Point{coordinates: {12.0, 56.0}, srid: 4326}
    })

    send(
      pid,
      {:positions_fetched,
       [
         %{icao: "MERGE1", lat: 57.0, lon: 13.0, timestamp: DateTime.to_unix(now)},
         %{icao: "LIVE1", lat: 58.0, lon: 14.0, timestamp: DateTime.to_unix(now)}
       ]}
    )

    send(pid, :refresh_data)
    assert {:ok, tracks} = LivePositionsService.get_all_tracks_snapshot()
    by_id = Map.new(tracks, &{&1.id, &1})

    assert by_id["MERGE1"].positions ==
             [[DateTime.to_unix(now), 57.0, 13.0], [DateTime.to_unix(older), 56.0, 12.0]]

    assert [%{id: "LIVE1"}] = LivePositionsService.get_track_by_id(["LIVE1", "unknown"])
  end

  test "groups Iridium positions under the source track ID" do
    now = DateTime.utc_now(:second)

    adsb_position_fixture(%{
      icao: "TESTIR",
      timestamp: now,
      source_id: 5,
      pos_geo: %Geo.Point{coordinates: {12.0, 56.0}, srid: 4326}
    })

    start_service()

    assert %{positions: [[_, 56.0, 12.0]]} =
             LivePositionsService.get_track_by_id("IRIDIUM_SOURCE")

    assert LivePositionsService.get_track_by_id("TESTIR") == nil
  end

  test "refresh drops expired ship and actor-linked aircraft tracks" do
    pid = start_service()
    actor_fixture(%{name: "Watch flight", icao: "ABC001", type: :ngo})

    expired_aircraft = DateTime.to_unix(CaseManager.LivePositions.active_cutoff_adsb()) - 1
    expired_ship = DateTime.to_unix(CaseManager.LivePositions.active_cutoff_ais()) - 1

    send(
      pid,
      {:positions_fetched,
       [
         %{icao: "ABC001", lat: 1.0, lon: 2.0, timestamp: expired_aircraft},
         %{source_id: "expired-ship", lat: 2.0, lon: 3.0, timestamp: expired_ship}
       ]}
    )

    assert {:ok, [_, _]} = LivePositionsService.get_all_tracks_snapshot()
    send(pid, :refresh_data)
    assert {:ok, []} = LivePositionsService.get_all_tracks_snapshot()
  end

  test "keeps the name of a ship across consecutive position notifications", %{ngo_ship: ship} do
    pid = start_service()
    now = DateTime.utc_now(:second)

    original = %AISPosition{
      timestamp: DateTime.add(now, -30, :second),
      source: ship.source,
      source_id: ship.source_id,
      inside_target_area: 1,
      pos_geo: %Geo.Point{coordinates: {12.0, 35.0}, srid: 4326}
    }

    notify_insert(original)

    notify_insert(%{
      original
      | timestamp: now,
        pos_geo: %Geo.Point{coordinates: {13.0, 36.0}, srid: 4326}
    })

    assert {:ok, [%{name: name, positions: [_, _]}]} = GenServer.call(pid, :all_tracks_snapshot)
    assert name == ship.name
  end

  test "uses the source ID for an AIS vessel without a ship record" do
    start_service()

    notify_insert(%AISPosition{
      timestamp: DateTime.utc_now(:second),
      source: 1,
      source_id: 808_080,
      inside_target_area: 1,
      pos_geo: %Geo.Point{coordinates: {12.0, 35.0}, srid: 4326}
    })

    assert %{type: :ship, name: 808_080} = LivePositionsService.get_track_by_id(808_080)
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
