defmodule CaseManager.ZonesTest do
  use CaseManager.DataCase

  alias CaseManager.Zones

  describe "zones" do
    alias CaseManager.Zones.Zone

    import CaseManager.ZonesFixtures

    @invalid_attrs %{name: nil, primary_contacts: nil, wkt_string: nil}

    test "list_zones/0 returns all zones" do
      zone = zone_fixture()
      assert Zones.list_zones() == [zone]
    end

    test "get_zone!/1 returns the zone with given id" do
      zone = zone_fixture()
      assert Zones.get_zone!(zone.id) == zone
    end

    test "a missing zone or polygon leaves the optional geometry fields empty" do
      assert Zones.get_addresses_for_zones(nil, :primary) == []
      assert Zones.populate_wkt_text(%Zone{polygon: nil}).wkt_string == nil
      assert {:error, %Ecto.Changeset{}} = Zones.create_zone()
    end

    test "create_zone/1 with valid data creates a zone" do
      valid_attrs = %{
        name: "some name",
        primary_contacts: "some emails",
        wkt_string: "POLYGON ((30 10, 40 40, 20 40, 10 20, 30 10))"
      }

      assert {:ok, %Zone{} = zone} = Zones.create_zone(valid_attrs)
      assert zone.name == "some name"
      assert zone.primary_contacts == "some emails"
      assert %Geo.Polygon{} = zone.polygon
    end

    test "create_zone/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Zones.create_zone(@invalid_attrs)
    end

    test "update_zone/2 with valid data updates the zone" do
      zone = zone_fixture()

      update_attrs = %{
        name: "some updated name",
        primary_contacts: "some updated emails",
        wkt_string: "POLYGON ((0 0, 0 1, 1 1, 1 0, 0 0))"
      }

      assert {:ok, %Zone{} = zone} = Zones.update_zone(zone, update_attrs)
      assert zone.name == "some updated name"
      assert zone.primary_contacts == "some updated emails"
      assert %Geo.Polygon{} = zone.polygon
    end

    test "update_zone/2 with invalid data returns error changeset" do
      zone = zone_fixture()
      assert {:error, %Ecto.Changeset{}} = Zones.update_zone(zone, @invalid_attrs)
      assert zone == Zones.get_zone!(zone.id)
    end

    test "delete_zone/1 deletes the zone" do
      zone = zone_fixture()
      assert {:ok, %Zone{}} = Zones.delete_zone(zone)
      assert_raise Ecto.NoResultsError, fn -> Zones.get_zone!(zone.id) end
    end

    test "change_zone/1 returns a zone changeset" do
      zone = zone_fixture()
      assert %Ecto.Changeset{} = Zones.change_zone(zone)
    end

    test "get_zones_containing_point/1 returns zones containing the point" do
      wkt = "SRID=4326;POLYGON((0.0 0.0,0.0 10.0,10.0 10.0,10.0 0.0,0.0 0.0))"
      zone = zone_fixture(%{wkt_string: wkt})
      _inactive_zone = zone_fixture(%{wkt_string: wkt, active: false})

      point_inside = %Geo.Point{coordinates: {5, 5}, srid: 4326}
      point_outside = %Geo.Point{coordinates: {15, 15}, srid: 4326}

      assert [^zone] = Zones.get_zones_containing_point(point_inside)
      assert [] == Zones.get_zones_containing_point(point_outside)
    end

    test "get_addresses_for_zones/1 returns a comma-separated, unique list of emails" do
      zone1 = %Zone{primary_contacts: "a@b.com\nc@d.com\n e@f.com"}
      zone2 = %Zone{primary_contacts: "e@f.com"}

      assert Zones.get_addresses_for_zones([zone1, zone2], :to) == [
               "a@b.com",
               "c@d.com",
               "e@f.com"
             ]
    end

    test "populate_wkt_text/1 populates wkt_string" do
      wkt = "SRID=4326;POLYGON((30.0 10.0,40.0 40.0,20.0 40.0,10.0 20.0,30.0 10.0))"
      zone = zone_fixture(%{wkt_string: wkt})
      fetched_zone = Zones.get_zone!(zone.id)
      assert fetched_zone.wkt_string == wkt
    end
  end

  describe "cases" do
    import CaseManager.CasesFixtures
    import CaseManager.Positions
    alias CaseManager.Cases

    test "get_lkp_of_case/1 returns the last known position" do
      case_struct = case_fixture()
      assert is_nil(Cases.get_lkp_of_case(case_struct))

      pos_attrs = %{
        case_id: case_struct.id,
        pos_geo: %Geo.Point{coordinates: {5, 5}, srid: 4326},
        timestamp: DateTime.utc_now()
      }

      {:ok, position} = create_position(pos_attrs)
      case_with_pos = Cases.get_case!(case_struct.id)

      lkp = Cases.get_lkp_of_case(case_with_pos)
      assert lkp.id == position.id
    end
  end
end
