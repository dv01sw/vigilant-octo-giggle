defmodule CaseManagerWeb.WebContractTest do
  use ExUnit.Case, async: true

  test "exposes Phoenix imports through each web entry point" do
    entries = [
      {:router, "Phoenix.Router"},
      {:channel, "Phoenix.Channel"},
      {:controller, "Phoenix.Controller"},
      {:live_view, "Phoenix.LiveView"},
      {:live_component, "Phoenix.LiveComponent"},
      {:html, "Phoenix.Component"}
    ]

    for {entry, framework_module} <- entries do
      assert Macro.to_string(apply(CaseManagerWeb, entry, [])) =~ framework_module
    end
  end
end
