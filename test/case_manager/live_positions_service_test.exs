defmodule CaseManager.LivePositionsServiceTest do
  use ExUnit.Case, async: false

  alias CaseManager.Repo
  alias CaseManager.LivePositionsRepo
  alias CaseManager.LivePositions.{ADSBPosition, AISPosition, AISShip, ADSBAsset}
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
      adsb_asset_fixture(%{
        icao: "ABCDEF",
        source_id: 1
      })

    aircraft2 =
      adsb_asset_fixture(%{
        icao: "GHIJKL"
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
    LivePositionsRepo.delete_all(ADSBAsset)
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

    tracks = LivePositionsService.get_adsb_tracks()
    track = Enum.find(tracks, &(&1.id == "TEST123"))
    assert track != nil
    assert [[unix_now, 56.78, 12.34, _]] = track.positions, unix_now: DateTime.to_unix(now)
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

    [track] = LivePositionsService.get_ais_tracks()
    assert track.ship_id == 99
    unix_now = DateTime.to_unix(now)
    assert [[^unix_now, 65.43, 9.87, 270]] = track.positions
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

    tracks = LivePositionsService.get_adsb_tracks()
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
    tracks = LivePositionsService.get_adsb_tracks()
    assert Enum.any?(tracks, &(&1.id == "RESTART"))

    restart_service()

    # Verify state after restart
    tracks = LivePositionsService.get_adsb_tracks()
    assert Enum.any?(tracks, &(&1.id == "RESTART"))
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
    tracks = LivePositionsService.get_adsb_tracks()
    refute Enum.any?(tracks, &(&1.id == "IGNORED0"))
  end
end
