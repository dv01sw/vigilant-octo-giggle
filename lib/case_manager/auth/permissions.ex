defmodule CaseManager.Auth.Permissions do
  use Permit.Ecto.Permissions, actions_module: CaseManager.Auth.Actions

  def can(%{role: :admin}) do
    permit()
    |> all(CaseManager.Cases.Case)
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

  def can(%{role: :documentation}) do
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
  end

  def can(%{role: :readonly, id: user_id}) do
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
  def can(%{role: :user, id: user_id}) do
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

  # TODO: Can only mark cases as read_for_documentation (not as doucmented or reviewed)
  def can(%{role: :ops}) do
    permit()
    # TODO: When more recent then XX days
    |> read(CaseManager.Cases.Case)
    |> update(CaseManager.Cases.Case)
    |> create(CaseManager.Cases.Case)
    |> all(CaseManager.Positions.Position)
    |> read(CaseManager.Places.Place)
    |> read(CaseManager.Actors.Actor)
    |> read(CaseManager.Zones.Zone)
    |> read(CaseManager.MailTemplates.MailTemplate)
    |> read(CaseManager.Tags.Tag)
    |> read(CaseManager.Events.Event)
    |> create(CaseManager.Events.Event)
  end

  # TODO: Can only mark cases as read_for_documentation (not as doucmented or reviewed)
  def can(%{role: :ops_admin}) do
    permit()
    |> update(CaseManager.Cases.Case)
    |> read(CaseManager.Cases.Case)
    |> delete(CaseManager.Cases.Case)
    |> all(CaseManager.Places.Place)
    |> all(CaseManager.Actors.Actor)
    |> all(CaseManager.Zones.Zone)
    |> all(CaseManager.MailTemplates.MailTemplate)
    |> all(CaseManager.Events.Event)
    |> all(CaseManager.Positions.Position)
    |> all(CaseManager.Tags.Tag)
  end

  # TODO: Limit route to /live-map
  # Disable can read_cases?
  def can(%{role: :map_only}) do
    permit()
    |> read(CaseManager.Cases.Case)
  end

  # WILL THIS MATCH IF OTHER PREVIOUS MATCH??
  def can(%{id: user_id}) do
    permit()
    |> all(CaseManager.Events.Event, user_id: user_id)
  end

  def can(_user), do: permit()
end
