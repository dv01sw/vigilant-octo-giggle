defmodule CaseManager.Auth.Authorization do
  @moduledoc false
  use Permit.Ecto,
    permissions_module: CaseManager.Auth.Permissions,
    repo: CaseManager.Repo
end
