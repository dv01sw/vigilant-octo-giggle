defmodule CaseManager.Plugins.TestInvalidRegistration do
  alias CaseManager.Plugins.TestRegistration

  def id, do: :test_invalid_registration
  def datasources, do: [%{module: Task, placement: :invalid}]
  def map_tools, do: [%{id: "settings"}]

  def live_routes do
    TestRegistration.live_routes() |> Enum.map(&%{&1 | auth: :unsupported})
  end

  def controller_routes do
    TestRegistration.controller_routes() |> Enum.map(&%{&1 | auth: :unsupported})
  end
end
