defmodule CaseManagerWeb.EventControllerTest do
  use CaseManagerWeb.ConnCase, async: true

  import CaseManager.EventsFixtures
  import CaseManager.CasesFixtures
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

  describe "case events" do
    setup [:api_login]

    test "lists events belonging to the requested case", %{conn: conn} do
      case_record = case_fixture()
      included = event_fixture(%{cases: [case_record]})
      event_fixture()

      conn = get(conn, ~p"/api/cases/#{case_record}/events")
      assert [%{"id" => id}] = json_response(conn, 200)["data"]
      assert id == included.id
    end

    test "creates an event linked to the requested case and returns its details", %{conn: conn} do
      case_record = case_fixture()
      conn = post(conn, ~p"/api/cases/#{case_record}/events", event: @create_attrs)
      assert %{"id" => id} = json_response(conn, 201)["data"]

      conn = get(conn, ~p"/api/events/#{id}")

      assert %{"id" => ^id, "title" => "some title", "body" => "some body"} =
               json_response(conn, 200)["data"]

      assert [%{id: case_id}] = CaseManager.Events.get_event!(id).cases
      assert case_id == case_record.id
    end

    test "rejects invalid event data", %{conn: conn} do
      case_record = case_fixture()
      conn = post(conn, ~p"/api/cases/#{case_record}/events", event: @invalid_attrs)
      assert %{"errors" => errors} = json_response(conn, 422)
      assert errors != %{}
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

  describe "controller actions" do
    test "creates, lists, updates and removes an event", %{conn: conn} do
      created = dispatch_action(conn, :create, %{"event" => stringify(@create_attrs)})
      assert %{"id" => id} = json_response(created, 201)["data"]

      index = dispatch_action(conn, :index, %{})
      assert [%{"id" => ^id}] = json_response(index, 200)["data"]

      updated =
        dispatch_action(conn, :update, %{
          "id" => to_string(id),
          "event" => stringify(@update_attrs)
        })

      assert %{"id" => ^id, "title" => "some updated title"} = json_response(updated, 200)["data"]

      deleted = dispatch_action(conn, :delete, %{"id" => to_string(id)})
      assert response(deleted, 204) == ""
      assert json_response(dispatch_action(conn, :index, %{}), 200)["data"] == []
    end
  end

  defp dispatch_action(conn, action, params) do
    controller = CaseManagerWeb.EventController

    conn
    |> Phoenix.Controller.put_format("json")
    |> Map.put(:params, params)
    |> controller.call(controller.init(action))
  end

  defp stringify(attrs), do: Map.new(attrs, fn {key, value} -> {Atom.to_string(key), value} end)

  defp create_event(_) do
    event = event_fixture()
    %{event: event}
  end
end
