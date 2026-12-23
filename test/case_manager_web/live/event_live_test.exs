defmodule CaseManagerWeb.EventLiveTest do
  use CaseManagerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import CaseManager.AttachmentsFixtures
  import CaseManager.CasesFixtures
  import CaseManager.EventsFixtures

  import CaseManagerWeb.LoginUtils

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
          type: "test-type"
        })

      {:ok, _index_live, html} = live(conn, ~p"/events")

      assert html =~ event.title
      assert html =~ "/attachments/"
      assert html =~ "index-proof.pdf"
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

    test "links back to the case editor when opened from an associated case", %{conn: conn} do
      case_record = case_fixture()
      event = event_fixture(%{cases: [case_record]})

      path = ~p"/events/#{event}?#{[case_id: case_record.id, case_view: "edit"]}"
      {:ok, view, _html} = live(conn, path)

      assert has_element?(
               view,
               "#back-to-case a[href='/cases/#{case_record.id}/show/edit']",
               "Back to case"
             )

      refute has_element?(view, "#back-to-events")
    end

    test "links back to the case show page when opened from there", %{conn: conn} do
      case_record = case_fixture()
      event = event_fixture(%{cases: [case_record]})

      path = ~p"/events/#{event}?#{[case_id: case_record.id, case_view: "show"]}"
      {:ok, view, _html} = live(conn, path)

      assert has_element?(
               view,
               "#back-to-case a[href='/cases/#{case_record.id}']",
               "Back to case"
             )
    end

    test "ignores case return context when the case is not associated with the event", %{
      conn: conn,
      event: event
    } do
      unrelated_case = case_fixture()

      path = ~p"/events/#{event}?#{[case_id: unrelated_case.id, case_view: "edit"]}"
      {:ok, view, _html} = live(conn, path)

      refute has_element?(view, "#back-to-case")
      assert has_element?(view, "#back-to-events", "Back to events")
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
          type: "test-type"
        })

      {:ok, _show_live, html} = live(conn, ~p"/events/#{event}")

      assert html =~ "Attachments"
      assert html =~ "/attachments/"
      assert html =~ "?variant=thumb"
      assert html =~ "show-proof.png"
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
  end
end
