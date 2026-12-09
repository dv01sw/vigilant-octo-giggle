defmodule CaseManager.Auth.Permissions do
  @moduledoc false
  use Permit.Ecto.Permissions, actions_module: CaseManager.Auth.Actions

  def can(user) do
    user
    |> base_permissions()
    |> grant_plugin_permissions(user)
  end

  defp grant_plugin_permissions(permit, user) do
    Enum.reduce(CaseManager.Plugins.permission_grants(user), permit, fn
      {:all, resource}, acc -> all(acc, resource)
      {:read, resource}, acc -> read(acc, resource)
    end)
  end

  # defp cutoff_time() do
  #   # Get the current UTC DateTime
  #   {:ok, now} = DateTime.now("Etc/UTC")

  #   # Calculate 60 days ago
  #   DateTime.add(now, -600, :day)
  # end

  defp base_permissions(%{role: :admin}) do
    permit()
    |> all(CaseManager.Cases.Case)
    |> all(CaseManager.Attachments.Attachment)
    |> all(CaseManager.Places.Place)
    |> all(CaseManager.Actors.Actor)
    |> all(CaseManager.Zones.Zone)
    |> all(CaseManager.MailTemplates.MailTemplate)
    |> all(CaseManager.Events.Event)
    |> all(CaseManager.Positions.Position)
    |> all(CaseManager.Passengers.Passenger)
    |> all(CaseManager.Accounts.User)
    |> all(CaseManager.Tags.Tag)
  end

  defp base_permissions(%{role: :documentation, id: user_id}) do
    permit()
    |> all(CaseManager.Cases.Case)
    |> all(CaseManager.Places.Place)
    |> all(CaseManager.Actors.Actor)
    |> read(CaseManager.Zones.Zone)
    |> read(CaseManager.MailTemplates.MailTemplate)
    |> all(CaseManager.Events.Event)
    |> all(CaseManager.Positions.Position)
    |> all(CaseManager.Passengers.Passenger)
    |> all(CaseManager.Tags.Tag)
    |> all(CaseManager.Accounts.User, id: user_id)
  end

  defp base_permissions(%{role: :eb_3sc_documentation, id: user_id}) do
    permit()
    |> all(CaseManager.Cases.Case, name: {:like, "EB%"})
    |> all(CaseManager.Cases.Case, name: {:like, "3SC%"})
    |> all(CaseManager.Places.Place)
    |> all(CaseManager.Actors.Actor)
    |> read(CaseManager.Zones.Zone)
    |> read(CaseManager.MailTemplates.MailTemplate)
    |> all(CaseManager.Events.Event)
    |> all(CaseManager.Positions.Position)
    |> all(CaseManager.Passengers.Passenger)
    |> all(CaseManager.Tags.Tag)
    |> all(CaseManager.Accounts.User, id: user_id)
  end

  defp base_permissions(%{role: :readonly, id: user_id}) do
    permit()
    |> read(CaseManager.Cases.Case)
    |> read(CaseManager.Places.Place)
    |> read(CaseManager.Actors.Actor)
    |> read(CaseManager.Events.Event)
    |> read(CaseManager.Positions.Position)
    |> read(CaseManager.Passengers.Passenger)
    |> read(CaseManager.Tags.Tag)
    |> all(CaseManager.Accounts.User, id: user_id)
  end

  # TODO: Remove this role in the future
  defp base_permissions(%{role: :user, id: user_id}) do
    permit()
    |> read(CaseManager.Cases.Case)
    |> update(CaseManager.Cases.Case)
    |> create(CaseManager.Cases.Case)
    |> all(CaseManager.Places.Place)
    |> read(CaseManager.Actors.Actor)
    |> update(CaseManager.Actors.Actor)
    |> create(CaseManager.Actors.Actor)
    |> read(CaseManager.Zones.Zone)
    |> read(CaseManager.MailTemplates.MailTemplate)
    |> all(CaseManager.Events.Event)
    |> all(CaseManager.Positions.Position)
    |> all(CaseManager.Passengers.Passenger)
    |> read(CaseManager.Tags.Tag)
    |> all(CaseManager.Accounts.User, id: user_id)
  end

  defp base_permissions(%{role: :ops, id: user_id}) do
    permit()
    # TODO: When more recent then XX days
    # |> read(CaseManager.Cases.Case, occurred_at: {:>=, cutoff_time()})
    |> read(CaseManager.Cases.Case)
    |> update(CaseManager.Cases.Case)
    |> create(CaseManager.Cases.Case)
    |> read(CaseManager.Positions.Position)
    |> create(CaseManager.Positions.Position)
    |> read(CaseManager.Places.Place)
    |> read(CaseManager.Actors.Actor)
    # |> read(CaseManager.Zones.Zone)
    # |> read(CaseManager.MailTemplates.MailTemplate)
    # |> read(CaseManager.Tags.Tag)
    |> read(CaseManager.Events.Event)
    |> create(CaseManager.Events.Event)
    |> all(CaseManager.Accounts.User, id: user_id)
  end

  defp base_permissions(%{role: :commenter, id: user_id}) do
    permit()
    |> read(CaseManager.Cases.Case)
    |> read(CaseManager.Positions.Position)
    |> read(CaseManager.Places.Place)
    |> read(CaseManager.Actors.Actor)
    |> read(CaseManager.Zones.Zone)
    |> read(CaseManager.MailTemplates.MailTemplate)
    |> read(CaseManager.Tags.Tag)
    |> read(CaseManager.Events.Event)
    |> create(CaseManager.Events.Event)
    |> all(CaseManager.Accounts.User, id: user_id)
  end

  defp base_permissions(%{role: :ops_admin, id: user_id}) do
    permit()
    |> all(CaseManager.Cases.Case)
    |> all(CaseManager.Places.Place)
    |> all(CaseManager.Actors.Actor)
    |> all(CaseManager.Zones.Zone)
    |> all(CaseManager.MailTemplates.MailTemplate)
    |> all(CaseManager.Events.Event)
    |> all(CaseManager.Positions.Position)
    |> all(CaseManager.Tags.Tag)
    |> all(CaseManager.Accounts.User, id: user_id)
  end

  defp base_permissions(%{role: :map_only}) do
    permit()
  end

  defp base_permissions(_user), do: permit()
end
