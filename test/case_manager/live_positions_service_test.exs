defmodule CaseManager.LivePositionsServiceTest do
  use ExUnit.Case, async: false

  alias CaseManager.Repo
  alias CaseManager.LivePositionsRepo
  alias CaseManager.LivePositions.{ADSBPosition, AISPosition, AISShip}
  alias CaseManager.LivePositionsService
  import CaseManager.LivePositionsFixtures
  import CaseManager.ActorsFixtures

  setup do
    # Overwrite the Sandbox mode from test_helper.exs
    Ecto.Adapters.SQL.Sandbox.mode(CaseManager.LivePositionsRepo, :auto)
    # Checkout connections from the sandbox for both Repos
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)

    # Works with or without the following statement
    # :ok = Ecto.Adapters.SQL.Sandbox.checkout(LivePositionsRepo, sandbox: false)

    # Use manual mode to allow transactions to commit
    Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})
    # Ecto.Adapters.SQL.Sandbox.mode(LivePositionsRepo, {:shared, self()})

    # Start the supervisor which starts EctoWatch and LivePositionsService
    start_link_supervised!(Datasources.LivePositionsSupervisor)

    # Allow the LivePositionsService process to use these sandboxed connections
    service_pid = Process.whereis(CaseManager.LivePositionsService)
    :ok = Ecto.Adapters.SQL.Sandbox.allow(Repo, self(), service_pid)
    # :ok = Ecto.Adapters.SQL.Sandbox.allow(LivePositionsRepo, self(), service_pid)

    # Clear all positions before each test
    clean_up()
    CaseManager.LivePositionsService.clear_tracks()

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

    # Create test aircraft using fixtures
    aircraft1 =
      actor_fixture(%{
        icao: "ABCDEF",
        name: "ABCDEF",
        asset_of_interest: true
      })

    aircraft2 =
      actor_fixture(%{
        asset_of_interest: true,
        name: "A0A0A0",
        icao: "A0A0A0"
      })

    on_exit(fn ->
      clean_up()
    end)

    %{
      ngo_ship: ngo_ship,
      non_ngo_ship: non_ngo_ship,
      aircraft1: aircraft1,
      aircraft2: aircraft2
    }
  end

  def clean_up() do
    LivePositionsRepo.delete_all(ADSBPosition)
    LivePositionsRepo.delete_all(AISPosition)
    LivePositionsRepo.delete_all(AISShip)
  end

  defp restart_service() do
    Process.sleep(100)
    pid = Process.whereis(CaseManager.LivePositionsService)
    Process.exit(pid, :kill)
    Process.sleep(50)

    new_pid = Process.whereis(CaseManager.LivePositionsService)

    assert pid != new_pid
    :ok = Ecto.Adapters.SQL.Sandbox.allow(Repo, self(), new_pid)
  end

  test "inserts ADSBPosition and service receives it" do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    %ADSBPosition{
      icao: "TEST123",
      timestamp: now,
      source_id: 2,
      pos_geo: %Geo.Point{coordinates: {12.34, 56.78}, srid: 4326}
    }
    |> LivePositionsRepo.insert!()

    # EctoWatch listens to committed transactions only, wait briefly
    Process.sleep(50)

    tracks = LivePositionsService.get_all_tracks()
    track = Enum.find(tracks, &(&1.id == "TEST123"))
    assert track != nil
    assert [[unix, 56.78, 12.34]] = track.positions
    assert unix == DateTime.to_unix(now)
  end

  test "inserts AISPosition and service receives it" do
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
    |> LivePositionsRepo.insert!()

    Process.sleep(50)

    [track] = LivePositionsService.get_all_tracks()
    assert track.id == 99
    unix_now = DateTime.to_unix(now)
    assert [[^unix_now, 65.43, 9.87]] = track.positions
  end

  test "ignores ADSBPosition with source_id = 0" do
    %ADSBPosition{
      icao: "IGNORED",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      source_id: 0,
      pos_geo: %Geo.Point{coordinates: {1.0, 2.0}, srid: 4326}
    }
    |> LivePositionsRepo.insert!()

    Process.sleep(50)

    tracks = LivePositionsService.get_all_tracks()
    refute Enum.any?(tracks, &(&1.id == "IGNORED"))
  end

  test "ignores AISPosition if inside_target_area is 0" do
    LivePositionsRepo.delete_all(AISPosition)

    %AISPosition{
      mmsi: 999_999_999,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      source_id: 123,
      pos_geo: %Geo.Point{coordinates: {4.56, 7.89}, srid: 4326},
      inside_target_area: 0,
      course: 90
    }
    |> LivePositionsRepo.insert!()

    Process.sleep(50)

    refute Enum.any?(LivePositionsService.get_ais_tracks(), &(&1.ship_id == 123))
  end

  test "Positions from DB loaded correctly on start" do
    # Insert test position
    now = DateTime.truncate(DateTime.utc_now(), :second)

    %ADSBPosition{
      icao: "RESTART",
      timestamp: now,
      source_id: 2,
      pos_geo: %Geo.Point{coordinates: {12.34, 56.78}, srid: 4326}
    }
    |> LivePositionsRepo.insert!()

    # Wait for service to process
    Process.sleep(50)

    # Verify initial state
    tracks = LivePositionsService.get_all_tracks()
    assert Enum.any?(tracks, &(&1.id == "RESTART"))

    restart_service()

    # Wait for service to process
    Process.sleep(50)

    # Verify state after restart
    tracks = LivePositionsService.get_all_tracks()
    assert Enum.any?(tracks, &(&1.id == "RESTART"))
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

    restart_service()
    Process.sleep(200)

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
    %ADSBPosition{
      icao: "IGNORED0",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      source_id: 0,
      pos_geo: %Geo.Point{coordinates: {1.0, 2.0}, srid: 4326}
    }
    |> LivePositionsRepo.insert!()

    Process.sleep(50)
    tracks = LivePositionsService.get_all_tracks()
    refute Enum.any?(tracks, &(&1.id == "IGNORED0"))
  end

  test "when position from fetcher is for new track, a full track is broadcast" do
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
