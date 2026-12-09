defmodule CaseManager.Auth.Permissions do
  @moduledoc false
  use Permit.Ecto.Permissions, actions_module: CaseManager.Auth.Actions

  import Ecto.Query, only: [dynamic: 2, from: 2]

  alias CaseManager.Cases.Case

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

  defp base_permissions(%{role: :documentation_light, id: user_id}) do
    permit()
    |> all(CaseManager.Cases.Case, name: {:like, "EB%"})
    |> all(CaseManager.Cases.Case, name: {:like, "3SC%"})
    |> all(CaseManager.Places.Place)
    |> all(CaseManager.Actors.Actor)
    |> read(CaseManager.Zones.Zone)
    |> read(CaseManager.MailTemplates.MailTemplate)
    |> all(CaseManager.Events.Event, documentation_light_event_condition())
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

  defp documentation_light_event_condition do
    allowed_event_ids =
      from cases_event in "cases_events",
        join: case_record in Case,
        on: case_record.id == cases_event.case_id,
        where: like(case_record.name, "EB%") or like(case_record.name, "3SC%"),
        select: cases_event.event_id

    {
      fn event ->
        case event.cases do
          cases when is_list(cases) ->
            Enum.any?(cases, &allowed_case_name?(&1.name))

          _not_loaded ->
            false
        end
      end,
      fn _event ->
        dynamic([event], event.id in subquery(allowed_event_ids))
      end
    }
  end

  defp allowed_case_name?(name) when is_binary(name),
    do: String.starts_with?(name, ["EB", "3SC"])

  defp allowed_case_name?(_name), do: false
end
