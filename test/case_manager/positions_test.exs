defmodule CaseManager.PositionsTest do
  use CaseManager.DataCase

  alias CaseManager.Positions

  describe "positions" do
    alias CaseManager.Positions.Position

    import CaseManager.PositionsFixtures
    import CaseManager.CasesFixtures

    @invalid_attrs %{
      id: nil,
      timestamp: nil,
      speed: nil,
      source: nil,
      altitude: nil,
      course: nil,
      heading: nil,
      lat: nil,
      lon: nil,
      imported_from: nil,
      soft_deleted: nil,
      short_code: "fa8fhhhf"
    }

    test "list_positions/0 returns all positions" do
      position = position_fixture()
      assert Positions.list_positions() == [position]
    end

    test "get_position!/1 returns the position with given id" do
      position = position_fixture()
      assert Positions.get_position!(position.id, false) == position
    end

    test "create_position/1 with valid data creates a position" do
      valid_attrs = %{
        timestamp: ~U[2024-07-04 16:34:00Z],
        speed: "120.5",
        source: "some source",
        altitude: "120.5",
        course: "120.5",
        heading: "120.5",
        short_code: "13 / 17",
        imported_from: "some imported_from",
        soft_deleted: true
      }

      assert {:ok, %Position{} = position} = Positions.create_position(valid_attrs)
      assert position.timestamp == ~U[2024-07-04 16:34:00Z]
      assert position.speed == Decimal.new("120.5")
      assert position.source == "some source"
      assert position.altitude == Decimal.new("120.5")
      assert position.course == Decimal.new("120.5")
      assert position.heading == Decimal.new("120.5")
      assert position.lat == 13.0
      assert position.lon == 17.0
      assert position.imported_from == "some imported_from"
      assert position.soft_deleted == true
    end

    test "create_position/1 with short_code creates a position" do
      valid_attrs = %{
        timestamp: ~U[2024-07-04 16:34:00Z],
        speed: "120.5",
        source: "some source",
        altitude: "120.5",
        course: "120.5",
        heading: "120.5",
        short_code: "12 00 / 23 20"
      }

      assert {:ok, %Position{} = position} = Positions.create_position(valid_attrs)
      assert position.timestamp == ~U[2024-07-04 16:34:00Z]
      assert position.course == Decimal.new("120.5")
      assert position.lat == 12.0
      assert position.lon == 23.333333333333332
    end

    test "create_position/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Positions.create_position(@invalid_attrs)
    end

    test "create_position/1 with empty args returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Positions.create_position()
    end

    test "list_positions_for_case/1 returns all positions for a given case identifier" do
      case = case_fixture()
      position_fixture(%{item_id: case.id, timestamp: ~U[2024-07-04 16:34:00Z]})
      position_fixture(%{item_id: case.id, timestamp: ~U[2023-07-04 16:34:00Z]})

      positions = Positions.list_positions_for_case(case.id)
      assert length(positions) == 2
      assert Enum.all?(positions, fn p -> p.item_id == case.id end)
      assert Enum.all?(positions, fn p -> Map.has_key?(p, :short_code) end)
    end

    test "update_position/2 with valid data updates the position" do
      position = position_fixture()

      update_attrs = %{
        timestamp: ~U[2024-07-05 16:34:00Z],
        speed: "456.7",
        source: "some updated source",
        altitude: "456.7",
        course: "456.7",
        heading: "456.7",
        short_code: "13 / 17",
        imported_from: "some updated imported_from",
        soft_deleted: false
      }

      assert {:ok, %Position{} = position} = Positions.update_position(position, update_attrs)
      assert position.timestamp == ~U[2024-07-05 16:34:00Z]
      assert position.speed == Decimal.new("456.7")
      assert position.source == "some updated source"
      assert position.altitude == Decimal.new("456.7")
      assert position.course == Decimal.new("456.7")
      assert position.heading == Decimal.new("456.7")
      assert position.lat == 13.0
      assert position.lon == 17.0
      assert position.imported_from == "some updated imported_from"
      assert position.soft_deleted == false
    end

    test "update_position/2 with invalid data returns error changeset" do
      position = position_fixture()
      assert {:error, %Ecto.Changeset{}} = Positions.update_position(position, @invalid_attrs)
      assert position == Positions.get_position!(position.id, false)
    end

    test "delete_position/1 deletes the position" do
      position = position_fixture()
      assert {:ok, %Position{}} = Positions.delete_position(position)
      assert_raise Ecto.NoResultsError, fn -> Positions.get_position!(position.id) end
    end

    test "change_position/1 returns a position changeset" do
      position = position_fixture()
      assert %Ecto.Changeset{} = Positions.change_position(position)
    end

    test "create_position/1 with short_code sets consistent lat, lon and pos_geo" do
      attrs = %{
        timestamp: ~U[2024-07-05 16:34:00Z],
        short_code: "45.6789 / -12.3456",
        source: "some source"
      }

      assert {:ok, %Position{} = position} = Positions.create_position(attrs)
      assert position.lat == 45.6789
      assert position.lon == -12.3456
      assert position.pos_geo.coordinates == {-12.3456, 45.6789}
      assert position.pos_geo.srid == 4326
    end

    test "create_position/1 with lat and lon sets correct pos_geo" do
      attrs = %{
        timestamp: ~U[2024-07-05 16:34:00Z],
        lat: 45.6789,
        lon: -12.3456,
        source: "some source"
      }

      assert {:ok, %Position{} = position} = Positions.create_position(attrs)
      assert position.lat == Decimal.new("45.6789")
      assert position.lon == Decimal.new("-12.3456")
      assert position.pos_geo.coordinates == {-12.3456, 45.6789}
      assert position.pos_geo.srid == 4326
    end

    test "add_shortcode/1 adds correct short_code to position" do
      position =
        position_fixture(%{
          lat: 45.6789,
          lon: -12.3456,
          pos_geo: %Geo.Point{coordinates: {-12.3456, 45.6789}, srid: 4326}
        })

      updated_position = Positions.add_shortcode(position)
      assert updated_position.short_code == "45 40 44 / -12 20 44"
    end

    test "get_position!/2 populates short_code with correct lat/lon order" do
      position = position_fixture(%{lat: 45.6789, lon: -12.3456})
      retrieved_position = Positions.get_position!(position.id)
      assert retrieved_position.short_code == "45 40 44 / -12 20 44"
    end

    test "create_position/1 with pos_geo sets right lat lon" do
      attrs = %{
        timestamp: ~U[2024-07-05 16:34:00Z],
        pos_geo: %Geo.Point{coordinates: {-12.3456, 45.6789}, srid: 4326},
        source: "some source"
      }

      assert {:ok, %Position{} = position} = Positions.create_position(attrs)
      assert position.lat == 45.6789
      assert position.lon == -12.3456
      assert position.pos_geo.coordinates == {-12.3456, 45.6789}
      assert position.pos_geo.srid == 4326
    end

    test "get_position!/2 populates short_code with correct lat/lon order using pos_geo" do
      attrs = %{
        timestamp: ~U[2024-07-05 16:34:00Z],
        pos_geo: %Geo.Point{coordinates: {12.3456, 45.6789}, srid: 4326}
      }

      assert {:ok, %Position{} = position} = Positions.create_position(attrs)

      retrieved_position = Positions.get_position!(position.id)
      assert retrieved_position.short_code == "45 40 44 / 12 20 44"
    end
  end
end
