ExUnit.start()
Ecto.Adapters.SQL.Sandbox.mode(CaseManager.Repo, :manual)
# This will be overwritten in the service tests
Ecto.Adapters.SQL.Sandbox.mode(CaseManager.LivePositionsRepo, :manual)
