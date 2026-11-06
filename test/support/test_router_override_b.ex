defmodule CaseManager.Plugins.TestRouterOverrideB do
  def id, do: :test_router_override_b
  def router_override, do: CaseManagerWeb.Router
end
