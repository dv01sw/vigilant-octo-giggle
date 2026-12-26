defmodule CaseManagerWeb.LiveMap.EventBusTest do
  use ExUnit.Case, async: true

  alias CaseManagerWeb.LiveMap.EventBus
  alias Phoenix.LiveView.JS

  test "dispatch overloads produce the same command with equivalent arguments" do
    type = "center-map"
    detail = %{lat: 12.0, lon: 18.0}

    assert %JS{ops: [_]} = bare = EventBus.dispatch(type)
    assert bare == EventBus.dispatch(%JS{}, type)
    assert %JS{ops: [_]} = with_detail = EventBus.dispatch(type, detail)
    assert with_detail == EventBus.dispatch(%JS{}, type, detail)
    assert with_detail == EventBus.dispatch(type, detail, [])

    previous = JS.show(to: "#map")
    assert %JS{ops: [first, second]} = EventBus.dispatch(previous, type, detail, [])
    assert previous.ops == [first]
    assert with_detail.ops == [second]
  end

  test "local navigation can append to an existing JS command" do
    previous = JS.show(to: "#map")
    assert %JS{ops: [navigation]} = EventBus.push_local_state("/live-map/settings")

    assert %JS{ops: [first, ^navigation]} =
             EventBus.push_local_state(previous, "/live-map/settings")

    assert previous.ops == [first]
  end
end
