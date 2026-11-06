defmodule CaseManager.Plugins.RegistrationTest do
  use ExUnit.Case, async: true

  alias CaseManager.Plugins

  test "live positions hook is optional when no plugin supplies it" do
    assert Plugins.live_positions_policy([]) == nil
  end

  test "router override is optional and duplicate providers fail" do
    assert Plugins.router_override([]) == nil
    assert Plugins.error_renderer([]) == nil

    assert_raise ArgumentError, ~r/multiple plugin router overrides/, fn ->
      Plugins.router_override([
        CaseManager.Plugins.TestRouterOverrideA,
        CaseManager.Plugins.TestRouterOverrideB
      ])
    end
  end
end
