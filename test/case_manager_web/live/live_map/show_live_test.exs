defmodule CaseManagerWeb.LiveMap.ShowLiveTest do
  use CaseManagerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  setup :register_and_log_in_user

  test "fits the map under the header and marks the page for offline use", %{
    conn: conn,
    user: user
  } do
    document = conn |> get(~p"/live-map") |> html_response(200) |> LazyHTML.from_document()

    # The fullscreen layout makes the body exactly one viewport high (assets/css/app.css),
    # so the map fills the space under the header instead of a whole extra viewport.
    assert Enum.count(LazyHTML.query(document, "main[data-fullscreen-layout]")) == 1

    map = LazyHTML.query(document, "main[data-fullscreen-layout] .h-full #case-map")
    assert Enum.count(map) == 1

    assert Enum.empty?(LazyHTML.query(document, ".h-dvh"))

    assert LazyHTML.attribute(LazyHTML.query(document, "html"), "data-user-id") == [
             to_string(user.id)
           ]

    assert {:ok, _view, _html} = live(conn, ~p"/live-map")
  end
end
