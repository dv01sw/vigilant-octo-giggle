defmodule CaseManager.Events do
  @moduledoc """
  The Events context.
  """

  import Ecto.Query, warn: false
  alias CaseManager.Repo

  alias CaseManager.Events.Event

  @doc """
  Returns the list of events.

  ## Examples

      iex> list_events()
      [%Event{}, ...]

  """
  def list_events() do
    Repo.all(from e in Event, order_by: [desc: e.received_at])
  end

  @doc """
  Returns the list of events using Flop.

  ## Examples

      iex> list_events(params)
      [%Event{}, ...]

  """
  def list_events(params) do
    Flop.validate_and_run(Event, params, for: Event)
  end

  @doc """
  Returns the list of events for a case.

  ## Examples
  iex> list_events_for_case(1)
  [%Event{}, ...]
  """
  def list_events_for_case(case_id) do
    Repo.all(
      from e in Event,
        join: c in assoc(e, :cases),
        where: c.id == ^case_id,
        order_by: [desc: e.received_at],
        preload: [:cases]
    )
  end

  @doc """
  Gets a single event.

  Raises `Ecto.NoResultsError` if the Event does not exist.
  By default also preloads the cases relationship.

  ## Examples

      iex> get_event!(123)
      %Event{}

      iex> get_event!(456)
      ** (Ecto.NoResultsError)

  """
  def get_event!(id, preload \\ true) do
    Repo.one!(
      from c in Event,
        where: c.id == ^id,
        preload: ^if(preload, do: [:cases], else: [])
    )
  end

  @doc """
  Creates a event.

  ## Examples

      iex> create_event(%{field: value})
      {:ok, %Event{}}

      iex> create_event(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_event(attrs \\ %{}) do
    %Event{}
    |> Event.changeset(attrs)
    |> Repo.insert()
    |> broadcast(:event_created)
  end

  @doc """
  Updates a event.

  ## Examples

      iex> update_event(event, %{field: new_value})
      {:ok, %Event{}}

      iex> update_event(event, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_event(%Event{} = event, attrs) do
    event
    |> Event.changeset(attrs)
    |> Repo.update()
    |> broadcast(:event_updated)
  end

  @doc """
  Deletes a event.

  ## Examples

      iex> delete_event(event)
      {:ok, %Event{}}

      iex> delete_event(event)
      {:error, %Ecto.Changeset{}}

  """
  def delete_event(%Event{} = event) do
    Repo.delete(event)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking event changes.

  ## Examples

      iex> change_event(event)
      %Ecto.Changeset{data: %Event{}}

  """
  def change_event(%Event{} = event, attrs \\ %{}) do
    Event.changeset(event, attrs)
  end

  @doc """
  Creates or updates an event based on source_id and id.

  If an event with the same source_id or id exists, it will be replaced with the new values.
  If it doesn't exist, a new event will be created.

  ## Examples

      iex> create_or_update_event(%{source_id: "source-123", id: "123", title: "New Title"})
      {:ok, %Event{}}

  """
  # TODO: There is probly a more elegant way...
  def create_or_update_event_from_source_id(attrs) do
    {case_attrs, event_attrs} = Map.split(attrs, [:cases, "cases"])

    result =
      Repo.transaction(fn ->
        event =
          %Event{}
          |> Event.changeset(event_attrs)
          |> Repo.insert!(
            on_conflict: {:replace_all_except, [:id, :inserted_at]},
            conflict_target: [:type, :source_id],
            returning: true
          )

        if case_attrs != %{} do
          cases = case_attrs[:cases] || case_attrs["cases"]

          event
          |> Repo.preload(:cases)
          |> Event.changeset(%{cases: cases})
          |> Repo.update!()
        else
          event
        end
      end)

    case result do
      {:ok, event} -> broadcast({:ok, event}, :event_updated)
      {:error, _reason} -> result
    end
  end

  def subscribe do
    Phoenix.PubSub.subscribe(CaseManager.PubSub, "events")
  end

  def broadcast({:error, changeset}, _change_type), do: {:error, changeset}

  def broadcast({:ok, event}, change_type) do
    Phoenix.PubSub.broadcast(CaseManager.PubSub, "events", {change_type, event})
    {:ok, event}
  end

  @doc """
  Checks if an event is associated with a specific case.

  ## Examples

      iex> event_of_case?(event, case)
      true

  """
  def event_of_case?(%Event{cases: cases}, case) when is_list(cases) do
    Enum.any?(cases, fn e_case -> e_case.id == case.id end)
  end

  def event_of_case?(_event, _case), do: false
end
