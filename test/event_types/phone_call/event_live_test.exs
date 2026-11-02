defmodule CaseManager.EventTypes.PhoneCallEventLiveTest do
  use CaseManagerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import CaseManager.EventsFixtures
  import CaseManagerWeb.LoginUtils
  alias CaseManager.Events

  setup :login

  test "edits phone call details", %{conn: conn} do
    event =
      event_fixture(%{
        type: "phone_call",
        body: "Old notes",
        metadata: %{"number" => "123", "direction" => "incoming", "notes" => "Old notes"}
      })

    {:ok, show_live, _html} = live(conn, ~p"/events/#{event}/show/edit")
    assert has_element?(show_live, "#phone-call-fields")

    show_live
    |> form("#event-form",
      event: %{
        metadata: %{"number" => "456", "direction" => "outgoing", "notes" => "New notes"}
      }
    )
    |> render_submit()

    updated = Events.get_event!(event.id)
    assert updated.type == "phone_call"
    assert updated.body == "New notes"
    assert updated.metadata["number"] == "456"
    assert updated.metadata["direction"] == "outgoing"
  end
end
