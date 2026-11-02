defmodule CaseManager.EventTypes.PhoneCallCardTest do
  use CaseManagerWeb.ConnCase, async: true
  alias CaseManager.Events.Event
  import Phoenix.Component
  import Phoenix.LiveViewTest
  import CaseManagerWeb.EventCardComponent

  test "renders phone call details and notes from metadata" do
    event = %Event{
      id: "evt-call-1",
      type: "phone_call",
      title: "Ignored case title",
      body: "Caller requested assistance",
      received_at: ~U[2024-01-02 10:00:00Z],
      user: %CaseManager.Accounts.User{name: "Laura Agent"},
      metadata: %{
        "number" => "+34 600 123 456",
        "direction" => "incoming",
        "timestamp" => "2024-01-02T09:45",
        "notes" => "Caller requested assistance"
      }
    }

    assigns = %{event: event}

    document =
      rendered_to_string(~H"""
      <.event_card event={@event} />
      """)
      |> LazyHTML.from_fragment()

    title = document |> LazyHTML.query("#evt-call-1-card strong") |> LazyHTML.text()
    assert String.trim(title) == "Incoming phone call"
    refute title =~ "Laura Agent"
    refute title =~ "Ignored case title"

    table = document |> LazyHTML.query_by_id("phone_call_evt-call-1") |> LazyHTML.text()
    assert table =~ "User"
    assert table =~ "Laura Agent"
    assert table =~ "Number"
    assert table =~ "+34 600 123 456"
    assert table =~ "Call type"
    assert table =~ "Incoming"
    assert table =~ "Timestamp"
    assert table =~ "2024-01-02T09:45"

    assert document
           |> LazyHTML.query("#evt-call-1-card .hero-phone-arrow-down-left")
           |> LazyHTML.to_tree() != []

    notes = document |> LazyHTML.query_by_id("phone-call-notes-evt-call-1") |> LazyHTML.text()
    assert notes =~ "Caller requested assistance"
    assert length(String.split(notes, "Caller requested assistance")) == 2
  end

  test "renders phone calls without metadata" do
    event = %Event{
      id: "evt-call-2",
      type: "phone_call",
      title: "Phone call",
      body: "Phone call",
      received_at: ~U[2024-01-02 10:00:00Z],
      metadata: nil
    }

    assigns = %{event: event}

    document =
      rendered_to_string(~H"""
      <.event_card event={@event} />
      """)
      |> LazyHTML.from_fragment()

    assert document |> LazyHTML.query("#evt-call-2-card strong") |> LazyHTML.text() =~
             "Phone call"

    assert document |> LazyHTML.query_by_id("phone_call_evt-call-2") |> LazyHTML.text() == ""

    assert document |> LazyHTML.query_by_id("phone-call-notes-evt-call-2") |> LazyHTML.text() ==
             ""
  end

  test "renders an outgoing phone call title and icon" do
    event = %Event{
      id: "evt-call-3",
      type: "phone_call",
      title: "Ignored case title",
      body: "Followed up",
      received_at: ~U[2024-01-02 10:00:00Z],
      metadata: %{"direction" => "outgoing"}
    }

    assigns = %{event: event}

    document =
      rendered_to_string(~H"""
      <.event_card event={@event} />
      """)
      |> LazyHTML.from_fragment()

    assert document |> LazyHTML.query("#evt-call-3-card strong") |> LazyHTML.text() =~
             "Outgoing phone call"

    assert document
           |> LazyHTML.query("#evt-call-3-card .hero-phone-arrow-up-right")
           |> LazyHTML.to_tree() != []
  end

  test "renders a no answer phone call with its icon" do
    event = %Event{
      id: "evt-call-no-answer",
      type: "phone_call",
      title: "Ignored case title",
      body: "Phone call",
      received_at: ~U[2024-01-02 10:00:00Z],
      metadata: %{"direction" => "no_answer"}
    }

    assigns = %{event: event}

    document =
      rendered_to_string(~H"""
      <.event_card event={@event} />
      """)
      |> LazyHTML.from_fragment()

    assert document |> LazyHTML.query("#evt-call-no-answer-card strong") |> LazyHTML.text() =~
             "No answer"

    assert document
           |> LazyHTML.query("#evt-call-no-answer-card .hero-phone-x-mark")
           |> LazyHTML.to_tree() != []

    assert document |> LazyHTML.query_by_id("phone_call_evt-call-no-answer") |> LazyHTML.text() =~
             "Call type"
  end
end
