defmodule CaseManager.EventTypes.LogEntryEventLiveTest do
  use CaseManagerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import CaseManager.EventsFixtures
  import CaseManagerWeb.LoginUtils

  @update_attrs %{body: "some updated body", title: "some updated title"}
  @invalid_attrs %{body: nil, title: nil}

  setup :login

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
end
