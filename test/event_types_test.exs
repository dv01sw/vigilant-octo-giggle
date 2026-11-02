defmodule CaseManager.EventTypesTest do
  use ExUnit.Case, async: true

  alias CaseManager.EventTypes

  test "registers discovered type definitions" do
    definitions_dir = Path.expand("../lib/event_types", __DIR__)

    folder_types =
      definitions_dir
      |> Path.join("*/definition.ex")
      |> Path.wildcard()
      |> Enum.map(&(&1 |> Path.dirname() |> Path.basename()))

    assert folder_types != []
    assert Enum.sort(EventTypes.registered_types()) == Enum.sort(folder_types)
  end

  test "unknown event types retain the generic card and cannot be edited" do
    assert EventTypes.body("unrecognized") == CaseManagerWeb.EventCardBodies.Generic
    assert EventTypes.icon(%{type: "unrecognized"}) == "hero-paper-airplane"
    refute EventTypes.editable?("unrecognized")
  end
end
