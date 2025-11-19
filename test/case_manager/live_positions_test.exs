defmodule CaseManager.LivePositionsTest do
  use CaseManager.DataCase, async: true

  alias CaseManager.LivePositions

  describe "adsb_positions" do
    alias CaseManager.LivePositions.ADSBPosition

    import CaseManager.LivePositionsFixtures

    @invalid_attrs %{
      timestamp: nil,
      icao: nil,
      callsign: nil,
      altitude: nil,
      source_id: nil,
      registration: nil,
      pos_geo: nil
    }

    test "list_adsb_positions/0 returns all adsb_positions" do
      adsb_position = adsb_position_fixture()
      assert LivePositions.list_adsb_positions() == [adsb_position]
    end

    test "get_adsb_position!/1 returns the adsb_position with given id" do
      adsb_position = adsb_position_fixture()

      assert LivePositions.get_adsb_position!(adsb_position.icao, adsb_position.timestamp) ==
               adsb_position
    end

    test "create_adsb_position/1 with valid data creates a adsb_position" do
      unique_icao = "ICAO#{System.unique_integer([:positive])}"

      valid_attrs = %{
        timestamp: ~U[2025-05-08 11:19:00Z],
        icao: unique_icao,
        callsign: "some callsign",
        altitude: 120.5,
        source_id: 42,
        registration: "some registration",
        pos_geo: %Geo.Point{coordinates: {0.0, 0.0}, srid: 4326}
      }

      assert {:ok, %ADSBPosition{} = adsb_position} =
               LivePositions.create_adsb_position(valid_attrs)

      assert adsb_position.timestamp == ~U[2025-05-08 11:19:00Z]
      assert adsb_position.icao == valid_attrs.icao
      assert adsb_position.callsign == "some callsign"
      assert adsb_position.altitude == 120.5
      assert adsb_position.source_id == 42
      assert adsb_position.registration == "some registration"
    end

    test "create_adsb_position/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = LivePositions.create_adsb_position(@invalid_attrs)
    end

    test "update_adsb_position/2 with valid data updates the adsb_position" do
      adsb_position = adsb_position_fixture()

      update_attrs = %{
        callsign: "some updated callsign",
        altitude: 456.7,
        source_id: 43,
        registration: "some updated registration",
        pos_geo: %Geo.Point{coordinates: {0.0, 0.0}, srid: 4326}
      }

      assert {:ok, %ADSBPosition{} = adsb_position} =
               LivePositions.update_adsb_position(adsb_position, update_attrs)

      assert adsb_position.icao == adsb_position.icao
      assert adsb_position.callsign == "some updated callsign"
      assert adsb_position.altitude == 456.7
      assert adsb_position.source_id == 43
      assert adsb_position.registration == "some updated registration"
    end

    test "update_adsb_position/2 with invalid data returns error changeset" do
      adsb_position = adsb_position_fixture()

      assert {:error, %Ecto.Changeset{}} =
               LivePositions.update_adsb_position(adsb_position, @invalid_attrs)

      assert adsb_position ==
               LivePositions.get_adsb_position!(adsb_position.icao, adsb_position.timestamp)
    end

    test "delete_adsb_position/1 deletes the adsb_position" do
      adsb_position = adsb_position_fixture()
      assert {:ok, %ADSBPosition{}} = LivePositions.delete_adsb_position(adsb_position)

      assert_raise Ecto.NoResultsError, fn ->
        LivePositions.get_adsb_position!(adsb_position.icao, adsb_position.timestamp)
      end
    end

    test "change_adsb_position/1 returns a adsb_position changeset" do
      adsb_position = adsb_position_fixture()
      assert %Ecto.Changeset{} = LivePositions.change_adsb_position(adsb_position)
    end
  end

  describe "ais_ships" do
    alias CaseManager.LivePositions.AISShip

    import CaseManager.LivePositionsFixtures

    @invalid_attrs %{name: nil, type: nil, mmsi: nil, source: nil, source_id: nil}

    test "list_ais_ships/0 returns all ais_ships" do
      ais_ship = ais_ship_fixture()
      assert LivePositions.list_ais_ships() == [ais_ship]
    end

    test "get_ais_ship!/3 returns the ais_ship with given mmsi, source and source_id" do
      ais_ship = ais_ship_fixture()

      assert LivePositions.get_ais_ship!(ais_ship.mmsi, ais_ship.source, ais_ship.source_id) ==
               ais_ship
    end

    test "create_ais_ship/1 with valid data creates a ais_ship" do
      mmsi = System.unique_integer([:positive])
      source_id = System.unique_integer([:positive])
      valid_attrs = %{name: "some name", type: 42, mmsi: mmsi, source: 1, source_id: source_id}

      assert {:ok, %AISShip{} = ais_ship} = LivePositions.create_ais_ship(valid_attrs)
      assert ais_ship.name == "some name"
      assert ais_ship.type == 42
      assert ais_ship.mmsi == mmsi
      assert ais_ship.source == 1
      assert ais_ship.source_id == source_id
    end

    test "create_ais_ship/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = LivePositions.create_ais_ship(@invalid_attrs)
    end

    test "update_ais_ship/2 with valid data updates the ais_ship" do
      ais_ship = ais_ship_fixture()

      update_attrs = %{
        name: "some updated name",
        type: 43,
        mmsi: System.unique_integer([:positive]),
        source: 2,
        source_id: System.unique_integer([:positive])
      }

      assert {:ok, %AISShip{} = ais_ship} =
               LivePositions.update_ais_ship(ais_ship, update_attrs)

      assert ais_ship.name == "some updated name"
      assert ais_ship.type == 43
      assert ais_ship.mmsi == update_attrs.mmsi
      assert ais_ship.source == update_attrs.source
      assert ais_ship.source_id == update_attrs.source_id
    end

    test "update_ais_ship/2 with invalid data returns error changeset" do
      ais_ship = ais_ship_fixture()

      assert {:error, %Ecto.Changeset{}} =
               LivePositions.update_ais_ship(ais_ship, @invalid_attrs)

      assert ais_ship ==
               LivePositions.get_ais_ship!(ais_ship.mmsi, ais_ship.source, ais_ship.source_id)
    end

    test "delete_ais_ship/1 deletes the ais_ship" do
      ais_ship = ais_ship_fixture()
      assert {:ok, %AISShip{}} = LivePositions.delete_ais_ship(ais_ship)

      assert_raise Ecto.NoResultsError, fn ->
        LivePositions.get_ais_ship!(ais_ship.mmsi, ais_ship.source, ais_ship.source_id)
      end
    end

    test "change_ais_ship/1 returns a ais_ship changeset" do
      ais_ship = ais_ship_fixture()
      assert %Ecto.Changeset{} = LivePositions.change_ais_ship(ais_ship)
    end
  end

  describe "ais_positions" do
    alias CaseManager.LivePositions.AISPosition

    import CaseManager.LivePositionsFixtures

    @invalid_attrs %{
      status: nil,
      timestamp: nil,
      speed: nil,
      mmsi: nil,
      source: nil,
      source_id: nil,
      course: nil,
      heading: nil,
      pos_geo: nil
    }

    test "get_ais_position!/1 returns the ais_position with given id" do
      ais_position = ais_position_fixture()

      assert LivePositions.get_ais_position!(ais_position.mmsi, ais_position.timestamp) ==
               ais_position
    end

    test "create_ais_position/1 with valid data creates a ais_position" do
      valid_attrs = %{
        status: 42,
        timestamp: ~U[2025-05-08 12:13:00Z],
        speed: 42,
        mmsi: 123_456_789,
        source: 1,
        source_id: 42,
        course: 42,
        heading: 42,
        pos_geo: %Geo.Point{coordinates: {0.0, 0.0}, srid: 4326}
      }

      assert {:ok, %AISPosition{} = ais_position} =
               LivePositions.create_ais_position(valid_attrs)

      assert ais_position.status == 42
      assert ais_position.timestamp == ~U[2025-05-08 12:13:00Z]
      assert ais_position.speed == 42
      assert ais_position.mmsi == 123_456_789
      assert ais_position.source == 1
      assert ais_position.source_id == 42
      assert ais_position.course == 42
      assert ais_position.heading == 42
    end

    test "create_ais_position/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = LivePositions.create_ais_position(@invalid_attrs)
    end

    test "update_ais_position/2 with valid data updates the ais_position" do
      ais_position = ais_position_fixture()

      update_attrs = %{
        status: 43,
        timestamp: ~U[2025-05-09 12:13:00Z],
        speed: 43,
        course: 43,
        heading: 43
      }

      assert {:ok, %AISPosition{} = ais_position} =
               LivePositions.update_ais_position(ais_position, update_attrs)

      assert ais_position.status == 43
      assert ais_position.timestamp == ~U[2025-05-09 12:13:00Z]
      assert ais_position.speed == 43
      assert ais_position.status == 43
      assert ais_position.speed == 43
      assert ais_position.course == 43
      assert ais_position.heading == 43
    end

    test "update_ais_position/2 with invalid data returns error changeset" do
      ais_position = ais_position_fixture()

      assert {:error, %Ecto.Changeset{}} =
               LivePositions.update_ais_position(ais_position, @invalid_attrs)

      assert ais_position ==
               LivePositions.get_ais_position!(ais_position.mmsi, ais_position.timestamp)
    end

    test "delete_ais_position/1 deletes the ais_position" do
      ais_position = ais_position_fixture()
      assert {:ok, %AISPosition{}} = LivePositions.delete_ais_position(ais_position)

      assert_raise Ecto.NoResultsError, fn ->
        LivePositions.get_ais_position!(ais_position.mmsi, ais_position.timestamp)
      end
    end

    test "change_ais_position/1 returns a ais_position changeset" do
      ais_position = ais_position_fixture()
      assert %Ecto.Changeset{} = LivePositions.change_ais_position(ais_position)
    end
  end
end
