defmodule CaseManagerWeb.CaseControllerTest do
  use CaseManagerWeb.ConnCase, async: true

  import CaseManager.CasesFixtures

  alias CaseManager.Cases
  alias CaseManager.Cases.Case
  import CaseManagerWeb.LoginUtils

  @create_attrs %{
    name: "AP0401-2024",
    status: :open,
    occurred_at: ~U[2024-11-22 07:05:00Z]
  }
  @update_attrs %{
    name: "AP2001-2024",
    status: :ready_for_documentation,
    occurred_at: ~U[2024-11-23 07:05:00Z]
  }
  @invalid_attrs %{name: nil, status: nil, occurred_at: nil}

  setup %{conn: conn} do
    {:ok, conn: put_req_header(conn, "accept", "application/json")}
  end

  describe "index" do
    setup [:api_login]

    test "lists all cases", %{conn: conn} do
      conn = get(conn, ~p"/api/cases")
      assert json_response(conn, 200)["data"] == []
    end

    test "returns latest 7 days of cases by default", %{conn: conn} do
      now = DateTime.utc_now()
      case_fixture(%{created_at: DateTime.add(now, -1, :day)})
      case_fixture(%{created_at: DateTime.add(now, -2, :day)})
      case_fixture(%{created_at: DateTime.add(now, -10, :day)})
      case_fixture(%{created_at: DateTime.add(now, -17, :day)})

      conn = get(conn, ~p"/api/cases")
      assert length(json_response(conn, 200)["data"]) == 2
    end
  end

  describe "create case" do
    setup [:api_login]

    test "renders case when data is valid", %{conn: conn} do
      conn = post(conn, ~p"/api/cases", case: @create_attrs)
      assert %{"id" => id} = json_response(conn, 201)["data"]

      conn = get(conn, ~p"/api/cases/#{id}")

      assert %{
               "id" => ^id,
               "name" => "AP0401-2024",
               "occurred_at" => "2024-11-22T07:05:00Z",
               "status" => "open"
             } = json_response(conn, 200)["data"]
    end

    test "renders errors when data is invalid", %{conn: conn} do
      conn = post(conn, ~p"/api/cases", case: @invalid_attrs)
      assert json_response(conn, 422)["errors"] != %{}
    end

    test "rejects a status that is not allowed for the API user's role", %{conn: conn} do
      attrs = %{@create_attrs | name: "AP0402-2024", status: :queued}
      conn = post(conn, ~p"/api/cases", case: attrs)

      assert json_response(conn, 422)["errors"]["status"] == [
               "is not allowed for your role"
             ]

      assert Cases.get_cases_by_name(attrs.name) == []
    end
  end

  describe "update case" do
    setup [:api_login, :create_case]

    test "renders case when data is valid", %{
      conn: conn,
      case_struct: %Case{id: id} = case_struct
    } do
      # Add the base_updated_at field to the attrs
      attrs = Map.put(@update_attrs, :base_updated_at, case_struct.updated_at)
      conn = put(conn, ~p"/api/cases/#{case_struct}", case: attrs)
      assert %{"id" => ^id} = json_response(conn, 200)["data"]

      conn = get(conn, ~p"/api/cases/#{id}")

      assert %{
               "id" => ^id,
               "name" => "AP2001-2024",
               "occurred_at" => "2024-11-23T07:05:00Z",
               "status" => "ready_for_documentation"
             } = json_response(conn, 200)["data"]
    end

    test "can update case with events", %{
      conn: conn,
      case_struct: %Case{id: id} = case_struct
    } do
      # Create update payload with a new event
      attrs = %{
        base_updated_at: case_struct.updated_at,
        events: [
          %{
            body: "Test event body",
            title: "Test event title",
            type: "log_entry"
          }
        ]
      }

      conn = put(conn, ~p"/api/cases/#{case_struct}", case: attrs)
      response = json_response(conn, 200)["data"]

      %{
        "id" => ^id,
        "events" => events
      } = response

      assert length(events) == 1

      # Verify the event was associated with the case
      case_with_events = CaseManager.Cases.get_case!(id)
      assert length(case_with_events.events) == 1

      [event] = case_with_events.events
      assert event.body == "Test event body"
      assert event.title == "Test event title"
      assert event.type == "log_entry"

      # Now retrieve again, using API
      conn = get(conn, ~p"/api/cases/#{case_struct}")

      %{
        "id" => ^id,
        "events" => events
      } = json_response(conn, 200)["data"]

      assert length(events) == 1
    end

    test "can update case data and add multiple events", %{
      conn: conn,
      case_struct: case_struct
    } do
      id = case_struct.id

      attrs = %{
        base_updated_at: case_struct.updated_at,
        name: "AP2001-2024",
        status: :ready_for_documentation,
        occurred_at: ~U[2024-11-23 07:05:00Z],
        events: [
          %{
            body: "First event body",
            title: "First event",
            type: "alert"
          }
        ]
      }

      # First submission
      conn = put(conn, ~p"/api/cases/#{case_struct}", case: attrs)
      assert %{"id" => ^id} = json_response(conn, 200)["data"]

      # Get the updated case
      case_with_events = CaseManager.Cases.get_case!(id)

      # Save remote event to be used in the second submission
      first_event = case_with_events.events |> List.first() |> Map.from_struct()

      # Verify case data was updated
      assert case_with_events.name == "AP2001-2024"
      assert case_with_events.status == :ready_for_documentation

      # Verify events were created
      assert length(case_with_events.events) == 1

      # Add second event
      attrs = %{
        base_updated_at: case_with_events.updated_at,
        events: [
          %{
            body: first_event.body,
            title: first_event.title,
            type: first_event.type,
            id: first_event.id,
            received_at: first_event.received_at,
            source_id: first_event.source_id,
            timestamp: first_event.timestamp,
            metadata: first_event.metadata
          },
          %{
            body: "Second event body",
            title: "Second event",
            type: "log_entry"
          }
        ]
      }

      conn = put(conn, ~p"/api/cases/#{case_with_events}", case: attrs)
      assert %{"id" => ^id} = json_response(conn, 200)["data"]

      case_with_events = CaseManager.Cases.get_case!(id)

      event_bodies = Enum.map(case_with_events.events, & &1.body)
      event_titles = Enum.map(case_with_events.events, & &1.title)
      event_types = Enum.map(case_with_events.events, & &1.type)

      assert "First event body" in event_bodies
      assert "Second event body" in event_bodies
      assert "First event" in event_titles
      assert "Second event" in event_titles
      assert "alert" in event_types
      assert "log_entry" in event_types
    end

    test "rejects an events list that leaves out an event already on the case", %{
      conn: conn,
      case_struct: case_struct
    } do
      first = %{body: "First event body", title: "First event", type: "log_entry"}
      second = %{body: "Second event body", title: "Second event", type: "log_entry"}

      conn =
        put(conn, ~p"/api/cases/#{case_struct}",
          case: %{base_updated_at: case_struct.updated_at, events: [first]}
        )

      assert json_response(conn, 200)
      case_with_events = Cases.get_case!(case_struct.id)

      conn =
        put(conn, ~p"/api/cases/#{case_struct}",
          case: %{base_updated_at: case_with_events.updated_at, events: [second]}
        )

      assert json_response(conn, 422)["errors"]["events"] == ["is invalid"]

      assert [%{title: "First event"}] = Cases.get_case!(case_struct.id).events
    end

    test "renders errors when data is invalid", %{conn: conn, case_struct: case_struct} do
      conn = put(conn, ~p"/api/cases/#{case_struct}", case: @invalid_attrs)
      assert json_response(conn, 422)["errors"] != %{}
    end

    test "rejects a status that is not allowed for the API user's role", %{
      conn: conn,
      case_struct: case_struct
    } do
      attrs = %{
        status: :closed,
        base_updated_at: case_struct.updated_at
      }

      conn = put(conn, ~p"/api/cases/#{case_struct}", case: attrs)

      assert json_response(conn, 422)["errors"]["status"] == [
               "is not allowed for your role"
             ]

      assert CaseManager.Cases.get_case!(case_struct.id).status == :open
    end

    test "renders errors when base_updated_at is older than current updated at", %{
      conn: conn,
      case_struct: case_struct
    } do
      attrs =
        Map.put(
          @update_attrs,
          :base_updated_at,
          DateTime.add(case_struct.updated_at, -1, :second)
        )

      conn = put(conn, ~p"/api/cases/#{case_struct}", case: attrs)
      assert json_response(conn, 422)["errors"] != %{}
    end

    test "renders errors when base_updated_at is not present", %{
      conn: conn,
      case_struct: case_struct
    } do
      attrs = Map.delete(@update_attrs, :base_updated_at)
      conn = put(conn, ~p"/api/cases/#{case_struct}", case: attrs)
      assert json_response(conn, 422)["errors"] != %{}
    end

    test "renders errors when base_updated_at is newer than current updated at", %{
      conn: conn,
      case_struct: case_struct
    } do
      attrs =
        Map.put(@update_attrs, :base_updated_at, DateTime.add(case_struct.updated_at, 1, :second))

      conn = put(conn, ~p"/api/cases/#{case_struct}", case: attrs)
      assert json_response(conn, 422)["errors"] != %{}
    end

    test "renders errors when base_updated_at is not a valid datetime", %{
      conn: conn,
      case_struct: case_struct
    } do
      attrs = Map.put(@update_attrs, :base_updated_at, "not a datetime")
      conn = put(conn, ~p"/api/cases/#{case_struct}", case: attrs)
      assert json_response(conn, 422)["errors"] != %{}
    end
  end

  describe "delete case" do
    setup [:api_login, :create_case]

    test "deletes chosen case", %{conn: conn, case_struct: case_struct} do
      conn = delete(conn, ~p"/api/cases/#{case_struct}")
      assert response(conn, 204)

      assert_error_sent 404, fn ->
        get(conn, ~p"/api/cases/#{case_struct}")
      end
    end
  end

  describe "unauthorized" do
    test "returns a 401 if the user is not logged in", %{conn: conn} do
      conn = get(conn, ~p"/api/cases")
      assert response(conn, 401)
    end
  end

  describe "delete_all endpoint" do
    setup [:api_login]

    test "deletes all cases when ENABLE_API_DANGEROUS_DELETE=true", %{conn: conn} do
      Application.put_env(:case_manager, :enable_dangerous_delete, true)
      on_exit(fn -> Application.put_env(:case_manager, :enable_dangerous_delete, false) end)

      # Create some cases
      case_fixture()
      case_fixture()
      case_fixture()

      conn = post(conn, ~p"/api/delete-all")
      assert json_response(conn, 200)
      assert json_response(conn, 200)["deleted"] == 3

      # Verify cases are gone
      conn = get(conn, ~p"/api/cases")
      assert json_response(conn, 200)["data"] == []
    end

    test "delete_all endpoint is not available when ENABLE_API_DANGEROUS_DELETE is not true", %{
      conn: conn
    } do
      Application.put_env(:case_manager, :enable_dangerous_delete, false)

      # Create a case
      case_fixture()

      conn = post(conn, ~p"/api/delete-all")
      assert json_response(conn, 404)["errors"]["detail"] == "Not Found"
    end
  end

  describe "find case by name" do
    setup [:api_login]

    test "finds a case by name and returns the most recent", %{conn: conn} do
      # Create cases with similar names
      _older_case =
        case_fixture(%{
          name: "AP0123-2022",
          created_at: ~U[2023-01-01 00:00:00Z]
        })

      newest_case =
        case_fixture(%{
          name: "AP0123-2025",
          created_at: ~U[2025-01-01 00:00:00Z]
        })

      _middle_case =
        case_fixture(%{
          name: "AP0123-2024",
          created_at: ~U[2023-06-01 00:00:00Z]
        })

      # Also create a case with a different name
      case_fixture(%{name: "EB9999-2024"})

      # Test with the partial name that should match multiple cases
      conn = get(conn, ~p"/api/cases/name/AP0123")

      # Should return the newest matching case
      assert %{"id" => id} = json_response(conn, 200)["data"]
      assert id == newest_case.id
      assert json_response(conn, 200)["data"]["name"] == "AP0123-2025"
    end

    test "returns 404 when no matching case is found", %{conn: conn} do
      conn = get(conn, ~p"/api/cases/name/NONEXISTENT")
      assert json_response(conn, 404)["errors"]["detail"] == "No case found with that name"
    end
  end

  defp create_case(_) do
    case = case_fixture()
    %{case_struct: case}
  end
end
