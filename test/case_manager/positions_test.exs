defmodule CaseManager.PositionsTest do
  use CaseManager.DataCase, async: true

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
      imported_from: nil,
      short_code: "fa8fhhhf"
    }

    test "list_positions/0 returns all positions" do
      position =
        position_fixture(%{
          short_code: nil,
          pos_geo: %Geo.Point{coordinates: {12.3456, 45.6789}, srid: 4326}
        })

      assert Positions.list_positions() == [position]
    end

    test "get_position!/1 returns the position with given id" do
      position = position_fixture()
      assert Positions.get_position!(position.id) == position
    end

    test "create_position/1 with valid data creates a position" do
      case = case_fixture()

      valid_attrs = %{
        timestamp: ~U[2024-07-04 16:34:00Z],
        speed: "12.5",
        source: "some source",
        altitude: "120.5",
        course: "120.5",
        course_type: "underway",
        heading: "120.5",
        short_code: "13 / 17",
        imported_from: "some imported_from",
        case_id: case.id
      }

      assert {:ok, %Position{} = position} = Positions.create_position(valid_attrs)
      assert position.timestamp == ~U[2024-07-04 16:34:00Z]
      assert position.speed == Decimal.new("12.5")
      assert position.source == "some source"
      assert position.altitude == Decimal.new("120.5")
      assert position.course == Decimal.new("120.5")
      assert position.course_type == :underway
      assert position.heading == Decimal.new("120.5")
      assert position.imported_from == "some imported_from"
    end

    test "create_position/1 with short_code creates a position" do
      case = case_fixture()

      valid_attrs = %{
        timestamp: ~U[2024-07-04 16:34:00Z],
        speed: "12.5",
        source: "some source",
        altitude: "120.5",
        course: "120.5",
        heading: "120.5",
        short_code: "12 00 / 23 20",
        case_id: case.id
      }

      assert {:ok, %Position{} = position} = Positions.create_position(valid_attrs)
      assert position.timestamp == ~U[2024-07-04 16:34:00Z]
      assert position.pos_geo.coordinates == {23.333333333333332, 12.0}
    end

    test "create_position/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Positions.create_position(@invalid_attrs)
    end

    test "create_position/1 with empty args returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Positions.create_position()
    end

    test "list_positions_for_case/1 returns all positions for a given case id" do
      case = case_fixture()
      position_fixture(%{case_id: case.id, timestamp: ~U[2024-07-04 16:34:00Z]})
      position_fixture(%{case_id: case.id, timestamp: ~U[2023-07-04 16:34:00Z]})

      positions = Positions.list_positions_for_case(case.id)
      assert length(positions) == 2
      assert Enum.all?(positions, fn p -> p.case_id == case.id end)
      assert Enum.all?(positions, fn p -> Map.has_key?(p, :short_code) end)
    end

    test "Cannot submit a position without a case" do
      assert {:error, %Ecto.Changeset{} = changeset} =
               Positions.create_position(%{
                 timestamp: ~U[2024-07-04 16:34:00Z],
                 pos_geo: %Geo.Point{coordinates: {12.3456, 45.6789}, srid: 4326}
               })

      assert "can't be blank" in errors_on(changeset).case_id
    end

    test "update_position/2 with valid data updates the position" do
      position = position_fixture()

      update_attrs = %{
        timestamp: ~U[2024-07-05 16:34:00Z],
        speed: "56.7",
        source: "some updated source",
        altitude: "456.7",
        course: "156.7",
        heading: "186.7",
        short_code: "13 / 17",
        imported_from: "some updated imported_from"
      }

      assert {:ok, %Position{} = position} = Positions.update_position(position, update_attrs)
      assert position.timestamp == ~U[2024-07-05 16:34:00Z]
      assert position.speed == Decimal.new("56.7")
      assert position.source == "some updated source"
      assert position.altitude == Decimal.new("456.7")
      assert position.course == Decimal.new("156.7")
      assert position.heading == Decimal.new("186.7")
      assert position.pos_geo.coordinates == {17.0, 13.0}
      assert position.imported_from == "some updated imported_from"
    end

    test "update_position/2 with invalid data returns error changeset" do
      position = position_fixture()
      assert {:error, %Ecto.Changeset{}} = Positions.update_position(position, @invalid_attrs)
      assert position == Positions.get_position!(position.id, true)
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

    test "create_position/1 with short_code sets consistent pos_geo" do
      case = case_fixture()

      attrs = %{
        timestamp: ~U[2024-07-05 16:34:00Z],
        short_code: "45.6789 / -12.3456",
        source: "some source",
        case_id: case.id
      }

      assert {:ok, %Position{} = position} = Positions.create_position(attrs)
      assert position.pos_geo.coordinates == {-12.3456, 45.6789}
      assert position.pos_geo.srid == 4326
    end

    test "get_position!/2 populates short_code with correct lat/lon order using pos_geo" do
      case = case_fixture()

      attrs = %{
        timestamp: ~U[2024-07-05 16:34:00Z],
        pos_geo: %Geo.Point{coordinates: {12.3456, 45.6789}, srid: 4326},
        case_id: case.id
      }

      assert {:ok, %Position{} = position} = Positions.create_position(attrs)

      retrieved_position = Positions.get_position!(position.id)
      assert retrieved_position.short_code == "45 40 44 / 12 20 44"
    end
  end
end
