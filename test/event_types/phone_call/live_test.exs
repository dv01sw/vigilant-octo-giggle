defmodule CaseManager.EventTypes.PhoneCallLiveTest do
  use CaseManagerWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import CaseManager.CasesFixtures
  import CaseManagerWeb.LoginUtils
  alias CaseManager.Events

  defp create_case(_), do: %{caseStruct: case_fixture()}
  setup [:create_case, :login_admin]

  test "shows only configured fragments for the selected event type", %{
    conn: conn,
    caseStruct: case
  } do
    previous = Application.get_env(:case_manager, :event_fragments)

    on_exit(fn ->
      if previous,
        do: Application.put_env(:case_manager, :event_fragments, previous),
        else: Application.delete_env(:case_manager, :event_fragments)
    end)

    Application.put_env(:case_manager, :event_fragments, %{
      "log_entry" => ["Responder did not speak English"],
      "phone_call" => ["Call dropped"]
    })

    {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")
    assert has_element?(show_live, "#fragment-event_form_small_textarea-0")

    assert has_element?(
             show_live,
             "#event-form section > div > #fragments-event_form_small_textarea #fragment-event_form_small_textarea-0.text-xs"
           )

    refute has_element?(show_live, "#fragment-phone-call-notes-0")

    show_live
    |> element("#event_type_phone_call")
    |> render_change(%{"event" => %{"type" => "phone_call"}})

    assert has_element?(show_live, "#fragment-phone-call-notes-0")

    assert has_element?(
             show_live,
             "#phone-call-fields > #fragments-phone-call-notes #fragment-phone-call-notes-0.text-xs"
           )

    refute has_element?(show_live, "#fragment-event_form_small_textarea-0")

    show_live
    |> element("#event_type_log_entry")
    |> render_change(%{"event" => %{"type" => "log_entry"}})

    assert has_element?(show_live, "#fragment-event_form_small_textarea-0")
    refute has_element?(show_live, "#fragment-phone-call-notes-0")
  end

  test "adds a phone call with unvalidated metadata", %{conn: conn, caseStruct: case} do
    {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

    show_live
    |> form("#event-form", event: %{type: "phone_call"})
    |> render_change()

    show_live
    |> form("#event-form", event: %{metadata: %{direction: "incoming"}})
    |> render_change()

    assert has_element?(show_live, "#phone-call-number")
    assert has_element?(show_live, "#phone-call-direction")
    assert has_element?(show_live, "#phone-call-direction-incoming[type=radio][checked]")
    assert has_element?(show_live, "#phone-call-direction-outgoing[type=radio]")
    assert has_element?(show_live, "#phone-call-direction-no-answer[type=radio]")
    assert has_element?(show_live, "#phone-call-timestamp")
    assert has_element?(show_live, "#phone-call-notes")

    show_live
    |> form("#event-form",
      event: %{
        type: "phone_call",
        metadata: %{
          number: "+34 600 123 456",
          direction: "incoming",
          timestamp: "2026-11-02T14:30",
          notes: "Caller requested assistance"
        }
      }
    )
    |> render_submit()

    [event] = Events.list_events_for_case(case.id)

    assert event.type == "phone_call"
    assert event.body == "Caller requested assistance"

    assert event.metadata == %{
             "number" => "+34 600 123 456",
             "direction" => "incoming",
             "timestamp" => "2026-11-02T14:30",
             "notes" => "Caller requested assistance"
           }

    assert has_element?(show_live, "##{event.id}-card")
    assert render(show_live) =~ "Phone call created successfully"
  end

  test "adds a phone call with no answer", %{conn: conn, caseStruct: case} do
    {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

    show_live
    |> form("#event-form", event: %{type: "phone_call"})
    |> render_change()

    show_live
    |> form("#event-form", event: %{type: "phone_call", metadata: %{direction: "no_answer"}})
    |> render_submit()

    [event] = Events.list_events_for_case(case.id)
    assert event.metadata["direction"] == "no_answer"
    assert has_element?(show_live, "##{event.id}-card .hero-phone-x-mark")
  end

  test "switches comment types inside the message pane", %{conn: conn, caseStruct: case} do
    {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

    assert has_element?(show_live, "[data-dual-pane-layout]")
    assert has_element?(show_live, "#right-column #event_form_small_textarea")

    show_live
    |> form("#event-form", event: %{type: "phone_call"})
    |> render_change()

    assert has_element?(show_live, "#right-column #event-form")
    refute has_element?(show_live, "#right-column #event_form_small_textarea")

    show_live
    |> form("#event-form", event: %{type: "log_entry"})
    |> render_change()

    assert has_element?(show_live, "#right-column #event_form_small_textarea")
    assert has_element?(show_live, "#left-column")
  end

  test "allows a phone call without metadata", %{conn: conn, caseStruct: case} do
    {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

    show_live
    |> form("#event-form", event: %{type: "phone_call"})
    |> render_change()

    show_live
    |> form("#event-form", event: %{type: "phone_call"})
    |> render_submit()

    [event] = Events.list_events_for_case(case.id)
    assert event.type == "phone_call"
    assert event.body == "Phone call"
  end
end
