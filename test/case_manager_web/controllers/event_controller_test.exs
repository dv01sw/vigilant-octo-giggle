defmodule CaseManagerWeb.EventControllerTest do
  use CaseManagerWeb.ConnCase, async: true

  import CaseManager.EventsFixtures
  import CaseManagerWeb.LoginUtils

  @create_attrs %{
    title: "some title",
    body: "some body"
  }
  @update_attrs %{
    title: "some updated title",
    body: "some updated body"
  }
  @invalid_attrs %{title: nil, body: nil}

  setup %{conn: conn} do
    {:ok, conn: put_req_header(conn, "accept", "application/json")}
  end

  describe "index" do
    setup [:api_login]

    test "cannot list events", %{conn: conn} do
      conn = get(conn, "/api/events")
      assert response(conn, 404)
    end
  end

  describe "cannot create event through /events endpoint" do
    setup [:api_login]

    test "renders 404 when data is valid", %{conn: conn} do
      conn = post(conn, "/api/events", event: @create_attrs)
      assert response(conn, 404)
    end

    test "renders 404 when data is invalid", %{conn: conn} do
      conn = post(conn, "/api/events", event: @invalid_attrs)
      assert response(conn, 404)
    end
  end

  describe "cannot update event through /events endpoint" do
    setup [:create_event, :api_login]

    test "renders 404 when data is valid", %{conn: conn, event: event} do
      conn = put(conn, ~p"/api/events/#{event}", event: @update_attrs)
      assert response(conn, 404)
    end

    test "renders 404 when data is invalid", %{conn: conn, event: event} do
      conn = put(conn, ~p"/api/events/#{event}", event: @invalid_attrs)
      assert response(conn, 404)
    end
  end

  describe "cannot delete event through /events endpoint" do
    setup [:create_event, :api_login]

    test "fails with 404 when attempting to delete", %{conn: conn, event: event} do
      conn = delete(conn, ~p"/api/events/#{event}")
      assert response(conn, 404)
    end
  end

  defp create_event(_) do
    event = event_fixture()
    %{event: event}
  end
end
