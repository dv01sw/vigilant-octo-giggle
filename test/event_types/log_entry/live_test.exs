defmodule CaseManager.EventTypes.LogEntryLiveTest do
  use CaseManagerWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import CaseManager.CasesFixtures
  import CaseManagerWeb.LoginUtils
  alias CaseManager.Events

  defp create_case(_), do: %{caseStruct: case_fixture()}
  setup [:create_case, :login_admin]

  test "adds an event through small form", %{conn: conn, caseStruct: case} do
    {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

    refute has_element?(show_live, "#assoc_events .card")

    assert show_live
           |> form("#event-form", event: %{body: "Test event body"})
           |> render_submit()

    [event] = Events.list_events_for_case(case.id)

    assert has_element?(show_live, "##{event.id}-card")

    html = render(show_live)
    assert html =~ "Log entry created successfully"
    assert html =~ "Test event body"
  end
end
