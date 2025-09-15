defmodule CaseManager.LivePositionsRepo do
  use Ecto.Repo,
    otp_app: :case_manager,
    adapter: Ecto.Adapters.Postgres,
    types: CaseManager.PostgresTypes
end
