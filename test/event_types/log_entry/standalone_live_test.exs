defmodule CaseManager.EventTypes.LogEntryStandaloneLiveTest do
  use CaseManagerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import CaseManagerWeb.LoginUtils
  alias CaseManager.Events

  @create_attrs %{body: "some body", title: "some title"}
  @invalid_attrs %{body: nil, title: nil}

  setup :login

  test "saves new event", %{conn: conn} do
    {:ok, index_live, _html} = live(conn, ~p"/events")

    assert index_live |> element("a", "New Log Entry") |> render_click() =~
             "New Log Entry"

    assert_patch(index_live, ~p"/events/new")

    assert index_live
           |> form("#event-form", event: @invalid_attrs)
           |> render_change() =~ "can&#39;t be blank"

    assert index_live
           |> form("#event-form", event: @create_attrs)
           |> render_submit()

    assert_patch(index_live, ~p"/events")

    assert render(index_live) =~ "Event created successfully"
    assert Enum.any?(Events.list_events(), &(&1.type == "log_entry" and &1.title == "some title"))
  end
end
