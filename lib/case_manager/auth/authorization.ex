defmodule CaseManager.Auth.Authorization do
  use Permit.Ecto,
    permissions_module: CaseManager.Auth.Permissions,
    repo: CaseManager.Repo
end
