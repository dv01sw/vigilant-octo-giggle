ExUnit.start()
Ecto.Adapters.SQL.Sandbox.mode(CaseManager.Repo, :manual)
# This will be overwritten in the service tests
Ecto.Adapters.SQL.Sandbox.mode(CaseManager.LivePositionsRepo, :manual)

feature_excluded? =
  ExUnit.configuration()[:exclude]
  |> List.wrap()
  |> Enum.any?(fn
    :feature -> true
    {:feature, _value} -> true
    _other -> false
  end)

unless feature_excluded? do
  {:ok, _} = Application.ensure_all_started(:wallaby)
  Application.put_env(:wallaby, :base_url, CaseManagerWeb.Endpoint.url())
end
