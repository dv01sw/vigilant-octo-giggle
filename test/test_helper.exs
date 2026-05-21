ExUnit.start()

ExUnit.configure(
  exclude: [
    feature: true,
    imap_integration: true,
    mattermost_integration: true,
    s3_integration: true,
    requires_wallaby: true
  ]
)

Ecto.Adapters.SQL.Sandbox.mode(CaseManager.Repo, :manual)
# This will be overwritten in the service tests
Ecto.Adapters.SQL.Sandbox.mode(CaseManager.LivePositionsRepo, :manual)

tag_enabled? = fn tag ->
  included? =
    Enum.any?(List.wrap(ExUnit.configuration()[:include]), &(&1 in [tag, {tag, true}]))

  excluded? =
    Enum.any?(List.wrap(ExUnit.configuration()[:exclude]), &(&1 in [tag, {tag, true}]))

  included? || !excluded?
end

if tag_enabled?.(:requires_wallaby) do
  {:ok, _} = Application.ensure_all_started(:wallaby)
  Application.put_env(:wallaby, :base_url, CaseManagerWeb.Endpoint.url())
end
