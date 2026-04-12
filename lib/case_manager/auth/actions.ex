defmodule CaseManager.Auth.Actions do
  use Permit.Phoenix.Actions, router: CaseManagerWeb.Router

  @impl true
  def singular_actions, do: super() -- [:index]
end
