defmodule CaseManagerWeb.ZoneLiveTest do
  use CaseManagerWeb.ConnCase

  import Phoenix.LiveViewTest
  import CaseManager.ZonesFixtures
  import CaseManagerWeb.LoginUtils

  @create_attrs %{
    name: "some name",
    primary_contacts: "some emails",
    wkt_string: "POLYGON((0 0, 0 10, 10 10, 10 0, 0 0))"
  }
  @update_attrs %{
    name: "some updated name",
    primary_contacts: "some updated emails",
    wkt_string: "POLYGON((0 0, 0 20, 10 20, 10 0, 0 0))"
  }
  @invalid_attrs %{name: nil, primary_contacts: nil, wkt_string: nil}

  defp create_zone(_) do
    zone = zone_fixture()
    %{zone: zone}
  end

  describe "Unpriviledged" do
    setup [:create_zone, :login]

    test "lists all zones", %{conn: conn, zone: zone} do
      {:ok, _index_live, html} = live(conn, ~p"/zones")

      assert html =~ "Listing Zones"
      assert html =~ zone.name
    end

    test "cannot create zone", %{conn: conn} do
      {:error, {:live_redirect, _details}} =
        live(conn, ~p"/zones/new")
    end
  end

  describe "Index" do
    setup [:create_zone, :login_admin]

    test "lists all zones", %{conn: conn, zone: zone} do
      {:ok, _index_live, html} = live(conn, ~p"/zones")

      assert html =~ "Listing Zones"
      assert html =~ zone.name
    end

    test "saves new zone", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/zones")

      assert index_live |> element("a", "New Zone") |> render_click() =~
               "New Zone"

      assert_patch(index_live, ~p"/zones/new")

      assert index_live
             |> form("#zone-form", zone: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert index_live
             |> form("#zone-form", zone: @create_attrs)
             |> render_submit()

      assert_patch(index_live, ~p"/zones")

      html = render(index_live)
      assert html =~ "Zone created successfully"
      assert html =~ "some name"
    end

    test "updates zone in listing", %{conn: conn, zone: zone} do
      {:ok, index_live, _html} = live(conn, ~p"/zones")

      assert index_live |> element("#zones-#{zone.id} a", "Edit") |> render_click() =~
               "Edit Zone"

      assert_patch(index_live, ~p"/zones/#{zone}/edit")

      assert index_live
             |> form("#zone-form", zone: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert index_live
             |> form("#zone-form", zone: @update_attrs)
             |> render_submit()

      assert_patch(index_live, ~p"/zones")

      html = render(index_live)
      assert html =~ "Zone updated successfully"
      assert html =~ "some updated name"
    end

    test "deletes zone in listing", %{conn: conn, zone: zone} do
      {:ok, index_live, _html} = live(conn, ~p"/zones")

      assert index_live |> element("#zones-#{zone.id} a", "Delete") |> render_click()
      refute has_element?(index_live, "#zones-#{zone.id}")
    end
  end

  describe "Unpriviledged Show" do
    setup [:create_zone, :login]

    test "displays zone", %{conn: conn, zone: zone} do
      {:ok, _show_live, html} = live(conn, ~p"/zones/#{zone}")

      assert html =~ "Show Zone"
      assert html =~ zone.name
    end

    test "cannot edit zone", %{conn: conn, zone: zone} do
      {:error, {:live_redirect, _details}} =
        live(conn, ~p"/zones/#{zone}/show/edit")
    end
  end

  describe "Show" do
    setup [:create_zone, :login_admin]

    test "displays zone", %{conn: conn, zone: zone} do
      {:ok, _show_live, html} = live(conn, ~p"/zones/#{zone}")

      assert html =~ "Show Zone"
      assert html =~ zone.name
    end

    test "updates zone within modal", %{conn: conn, zone: zone} do
      {:ok, show_live, _html} = live(conn, ~p"/zones/#{zone}")

      assert show_live |> element("a", "Edit") |> render_click() =~
               "Edit Zone"

      assert_patch(show_live, ~p"/zones/#{zone}/show/edit")

      assert show_live
             |> form("#zone-form", zone: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert show_live
             |> form("#zone-form", zone: @update_attrs)
             |> render_submit()

      assert_patch(show_live, ~p"/zones/#{zone}")

      html = render(show_live)
      assert html =~ "Zone updated successfully"
      assert html =~ "some updated name"
    end
  end
end
