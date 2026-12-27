defmodule CaseManager.Plugins.TestConflictingRegistration do
  alias CaseManager.Plugins.TestRegistration

  def id, do: :test_conflicting_registration

  defdelegate live_routes(), to: TestRegistration
  defdelegate controller_routes(), to: TestRegistration
  defdelegate background_map_layers(), to: TestRegistration
  defdelegate datasources(), to: TestRegistration
  defdelegate live_positions_policy(), to: TestRegistration
  defdelegate map_tools(), to: TestRegistration
end
