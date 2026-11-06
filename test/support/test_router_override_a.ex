defmodule CaseManager.Plugins.TestRouterOverrideA do
  def id, do: :test_router_override_a
  def router_override, do: CaseManagerWeb.Router
end
