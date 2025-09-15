defmodule CaseManagerWeb.PositionControllerTest do
  use CaseManagerWeb.ConnCase, async: true

  import CaseManager.PositionsFixtures
  import CaseManager.CasesFixtures
  import CaseManagerWeb.LoginUtils

  @create_attrs %{
    timestamp: ~U[2024-11-22 07:25:00Z],
    speed: "12",
    source: "some source",
    lat: "120.5",
    lon: "120.5",
    heading: "120.5"
  }
  @update_attrs %{
    timestamp: ~U[2024-11-23 07:25:00Z],
    speed: "4",
    source: "some updated source",
    lat: "100",
    lon: "20",
    heading: "230"
  }
  @invalid_attrs %{timestamp: nil, speed: nil, source: nil, lat: nil, lon: nil, heading: nil}

  setup %{conn: conn} do
    {:ok, conn: put_req_header(conn, "accept", "application/json")}
  end

  describe "index" do
    setup [:api_login]

    test "cannot list positions", %{conn: conn} do
      conn = get(conn, "/api/positions")
      assert response(conn, 404)
    end
  end

  describe "cannot create position through /positions endpoint" do
    setup [:api_login]

    test "renders 404 when data is valid", %{conn: conn} do
      conn = post(conn, "/api/positions", position: @create_attrs)
      assert response(conn, 404)
    end

    test "renders 404 when data is invalid", %{conn: conn} do
      conn = post(conn, "/api/positions", position: @invalid_attrs)
      assert response(conn, 404)
    end
  end

  describe "update position" do
    setup [:create_position, :api_login]

    test "fails with 404 when attempting to update", %{conn: conn, position: position} do
      conn = put(conn, ~p"/api/positions/#{position}", position: @update_attrs)
      assert response(conn, 404)
    end
  end

  describe "create position through /cases/:case_id/positions endpoint" do
    setup [:create_case, :api_login]

    test "renders position when data is valid", %{conn: conn, case_struct: case_struct} do
      conn = post(conn, ~p"/api/cases/#{case_struct.id}/positions", position: @create_attrs)
      assert %{"id" => id} = json_response(conn, 201)["data"]

      conn = get(conn, ~p"/api/positions/#{id}")
      case_id = case_struct.id

      assert %{
               "id" => ^id,
               "heading" => 120.5,
               "lat" => 120.5,
               "lon" => 120.5,
               "source" => "some source",
               "speed" => 12.0,
               "timestamp" => "2024-11-22T07:25:00Z",
               "case_id" => ^case_id
             } = json_response(conn, 200)["data"]
    end

    test "renders errors when data is invalid", %{conn: conn, case_struct: case_struct} do
      conn = post(conn, ~p"/api/cases/#{case_struct.id}/positions", position: @invalid_attrs)
      assert json_response(conn, 422)["errors"] != %{}
    end
  end

  describe "delete position" do
    setup [:create_position, :api_login]

    test "fails with 404 when attempting to delete", %{conn: conn, position: position} do
      conn = delete(conn, ~p"/api/positions/#{position}")
      assert response(conn, 404)
    end
  end

  describe "Unauthenticated requests" do
    setup [:create_case]

    test "fails to list positions", %{conn: conn} do
      conn = get(conn, "/api/positions")
      assert response(conn, 404)
    end

    test "fails with 401 when attempting to create position", %{
      conn: conn,
      case_struct: case_struct
    } do
      conn = post(conn, ~p"/api/cases/#{case_struct.id}/positions", position: @create_attrs)
      assert response(conn, 401)
    end
  end

  defp create_case(_) do
    case = case_fixture()
    %{case_struct: case}
  end

  defp create_position(_) do
    position = position_fixture()
    %{position: position}
  end
end
