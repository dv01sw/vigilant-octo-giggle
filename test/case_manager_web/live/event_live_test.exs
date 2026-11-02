defmodule CaseManagerWeb.EventLiveTest do
  use CaseManagerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import CaseManager.AttachmentsFixtures
  import CaseManager.EventsFixtures

  import CaseManagerWeb.LoginUtils

  alias CaseManager.Events

  @create_attrs %{
    body: "some body",
    title: "some title"
  }
  @update_attrs %{
    body: "some updated body",
    title: "some updated title"
  }
  @invalid_attrs %{
    body: nil,
    title: nil
    ## TODO test invalid type
  }

  defp create_event(_) do
    event = event_fixture()
    %{event: event}
  end

  describe "Anonymous user" do
    setup [:create_event]

    test "cannot lists events", %{conn: conn} do
      {:error, _} = live(conn, ~p"/events")
    end
  end

  describe "Readonly user" do
    setup [:create_event, :login_readonly]

    test "can list all events", %{conn: conn, event: event} do
      {:ok, _index_live, html} = live(conn, ~p"/events")

      assert html =~ "Listing Events"
      assert html =~ event.title
    end

    test "cannot saves new event", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/events")

      refute has_element?(index_live, "a", "New Event")
    end

    test "cannot delete event in listing", %{conn: conn, event: event} do
      {:ok, index_live, _html} = live(conn, ~p"/events")

      refute has_element?(index_live, "#events-#{event.id} a", "Delete")
    end
  end

  describe "Index" do
    setup [:create_event, :login]

    test "lists all events", %{conn: conn, event: event} do
      {:ok, _index_live, html} = live(conn, ~p"/events")

      assert html =~ "Listing Events"
      assert html =~ event.title
    end

    test "lists persisted attachments on events index", %{conn: conn} do
      attachment =
        attachment_fixture(%{
          path: "uploads/index-attachment-proof.pdf",
          original_filename: "index-proof.pdf",
          content_type: "application/pdf"
        })

      event =
        event_fixture(%{
          attachments: [
            %{
              path: attachment.path,
              original_filename: attachment.original_filename,
              storage: attachment.storage,
              content_type: attachment.content_type
            }
          ],
          type: "log_entry"
        })

      {:ok, _index_live, html} = live(conn, ~p"/events")

      assert html =~ event.title
      assert html =~ "/attachments/"
      assert html =~ "index-proof.pdf"
    end

    test "saves new event", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/events")

      assert index_live |> element("a", "New manual Event") |> render_click() =~
               "New manual Event"

      assert_patch(index_live, ~p"/events/new")

      assert index_live
             |> form("#event-form", event: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert index_live
             |> form("#event-form", event: @create_attrs)
             |> render_submit()

      assert_patch(index_live, ~p"/events")

      html = render(index_live)
      assert html =~ "Event created successfully"
      assert html =~ "some title"
    end

    test "updates event in listing", %{conn: conn} do
      event = event_fixture(%{type: "log_entry"})
      {:ok, index_live, _html} = live(conn, ~p"/events")

      assert index_live |> element("#events-#{event.id} a", "Edit") |> render_click() =~
               "Edit Event"

      assert_patch(index_live, ~p"/events/#{event}/edit")

      assert index_live
             |> form("#event-form", event: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert index_live
             |> form("#event-form", event: @update_attrs)
             |> render_submit()

      assert_patch(index_live, ~p"/events")

      html = render(index_live)
      assert html =~ "Event updated successfully"
      assert html =~ "some updated title"
    end

    test "deletes event in listing", %{conn: conn, event: event} do
      {:ok, index_live, _html} = live(conn, ~p"/events")

      assert index_live |> element("#events-#{event.id} a", "Delete") |> render_click()
      refute has_element?(index_live, "#events-#{event.id}")
    end
  end

  describe "Show" do
    setup [:create_event, :login]

    test "displays event", %{conn: conn, event: event} do
      {:ok, _show_live, html} = live(conn, ~p"/events/#{event}")

      assert html =~ "Show Event"
      assert html =~ event.body
    end

    test "displays event attachments", %{conn: conn} do
      attachment =
        attachment_fixture(%{
          path: "uploads/show-attachment.png",
          original_filename: "show-proof.png",
          content_type: "image/png"
        })

      event =
        event_fixture(%{
          attachments: [
            %{
              path: attachment.path,
              original_filename: attachment.original_filename,
              storage: attachment.storage,
              content_type: attachment.content_type
            }
          ],
          type: "log_entry"
        })

      {:ok, _show_live, html} = live(conn, ~p"/events/#{event}")

      assert html =~ "Attachments"
      assert html =~ "/attachments/"
      assert html =~ "?variant=thumb"
      assert html =~ "show-proof.png"
    end

    test "updates event within modal", %{conn: conn} do
      event = event_fixture(%{type: "log_entry"})
      {:ok, show_live, _html} = live(conn, ~p"/events/#{event}")

      assert show_live |> element("a", "Edit") |> render_click() =~
               "Edit Event"

      assert_patch(show_live, ~p"/events/#{event}/show/edit")

      assert show_live
             |> form("#event-form", event: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert show_live
             |> form("#event-form", event: @update_attrs)
             |> render_submit()

      assert_patch(show_live, ~p"/events/#{event}")

      html = render(show_live)
      assert html =~ "Event updated successfully"
      assert html =~ "some updated body"
    end

    test "does not offer editing for an unregistered type", %{conn: conn, event: event} do
      {:ok, index_live, _html} = live(conn, ~p"/events")
      refute has_element?(index_live, "#events-#{event.id} a", "Edit Event")

      {:ok, show_live, _html} = live(conn, ~p"/events/#{event}")
      refute has_element?(show_live, "a", "Edit event")

      assert {:error, {:live_redirect, %{to: path}}} = live(conn, ~p"/events/#{event}/edit")
      assert path == ~p"/events/#{event}"

      assert {:error, {:live_redirect, %{to: show_path}}} =
               live(conn, ~p"/events/#{event}/show/edit")

      assert show_path == ~p"/events/#{event}"
    end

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
end
