defmodule CaseManagerWeb.EventCardComponentTest do
  use CaseManagerWeb.ConnCase, async: true
  import Phoenix.Component
  import Phoenix.LiveViewTest
  import CaseManagerWeb.EventCardComponent

  defp event_fixture do
    %{
      id: "evt-123",
      type: "test-type",
      title: "Test Event Title",
      body: "Test event body.",
      received_at: ~U[2024-01-16 12:00:00Z]
    }
  end

  test "renders event card with basic info" do
    event = event_fixture()
    assigns = %{event: event}

    rendered =
      rendered_to_string(~H"""
      <.event_card event={@event} />
      """)

    assert rendered =~ "Test Event Title"
    assert rendered =~ "test-type"
    assert rendered =~ "Test event body"
    assert rendered =~ "2024-01-16"
  end

  test "renders event card with navigation link" do
    event = event_fixture()
    path = "/events/#{event.id}"
    assigns = %{event: event, navigate_to: path}

    rendered =
      rendered_to_string(~H"""
      <.event_card event={@event} navigate_to={@navigate_to} />
      """)

    assert rendered =~ ~s(href="/events/evt-123")
    assert rendered =~ "Test Event Title"
  end

  test "renders event card with actions slot" do
    event = event_fixture()
    assigns = %{event: event}

    rendered =
      rendered_to_string(~H"""
      <.event_card event={@event}>
        <:actions>
          <a href="#">Delete</a>
        </:actions>
      </.event_card>
      """)

    assert rendered =~ "<a href=\"#\">Delete</a>"
  end

  defp email_event_fixture do
    %{
      id: "evt-456",
      type: "email",
      title: "Email Event Title",
      body: "This is the email body.",
      received_at: ~U[2024-01-02 10:00:00Z],
      metadata: %{
        "to" => "recipient@example.com",
        "cc" => "cc@example.com",
        "bcc" => "bcc@example.com",
        "subject" => "Email Subject"
      },
      from: "from@example.com"
    }
  end

  test "renders email event card with metadata" do
    event = email_event_fixture()
    assigns = %{event: event}

    rendered =
      rendered_to_string(~H"""
      <.event_card event={@event} />
      """)

    assert rendered =~ "To:"
    assert rendered =~ "recipient@example.com"
    assert rendered =~ "CC:"
    assert rendered =~ "cc@example.com"
    assert rendered =~ "BCC:"
    assert rendered =~ "bcc@example.com"
    assert rendered =~ "Email Subject"
    assert rendered =~ "<p>\nThis is the email body.</p>"
    assert rendered =~ "email"
  end

  test "limits email address headers to three recipients" do
    event =
      email_event_fixture()
      |> put_in(
        [:metadata, "to"],
        "one@example.com, two@example.com, three@example.com, four@example.com"
      )

    assigns = %{event: event}

    rendered =
      rendered_to_string(~H"""
      <.event_card event={@event} />
      """)

    assert rendered =~ "one@example.com, two@example.com, three@example.com, ..."
    refute rendered =~ "four@example.com"
  end
end
