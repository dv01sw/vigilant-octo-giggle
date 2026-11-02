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
    Repo.all(from e in Event, order_by: [desc: e.received_at], preload: [:user, :attachments])
  end

  @doc """
  Returns the list of events using Flop.

  ## Examples

      iex> list_events(params)
      [%Event{}, ...]

  """
  def list_events(params) do
    Event
    |> preload([:user, :attachments])
    |> Flop.validate_and_run(params, for: Event)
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
        preload: [:cases, :user, :attachments]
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
        preload: ^if(preload, do: [:cases, :user, :attachments], else: [])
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

  def create_event(attrs \\ %{}, user \\ nil)

  def create_event(attrs, nil) do
    %Event{}
    |> Event.changeset(attrs)
    |> Repo.insert()
    |> broadcast(:event_created)
    |> maybe_request_attachment_variants()
  end

  def create_event(attrs, user) do
    %Event{}
    |> Event.changeset(attrs, user)
    |> Repo.insert()
    |> broadcast(:event_created)
    |> maybe_request_attachment_variants()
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
    |> Repo.preload(:attachments)
    |> Event.changeset(attrs)
    |> Repo.update()
    |> broadcast(:event_updated)
    |> maybe_request_attachment_variants()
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
    event
    |> Repo.preload(:attachments)
    |> Event.changeset(attrs)
  end

  @doc """
  Creates or replaces an event based on type and source_id.

  Omitted optional fields and associations are cleared from an existing event.

  ## Examples

      iex> create_or_update_event_from_source_id(%{source_id: "source-123", type: "log_entry", body: "New body"})
      {:ok, %Event{}}

  """
  def create_or_update_event_from_source_id(attrs) do
    result =
      Repo.transaction(fn ->
        event =
          %Event{}
          |> Event.source_changeset(
            Map.drop(attrs, [:cases, "cases", :attachments, "attachments"])
          )
          |> Repo.insert!(
            on_conflict: {:replace_all_except, [:id, :inserted_at]},
            conflict_target: [:type, :source_id],
            returning: true
          )

        event
        |> Repo.preload([:cases, :attachments])
        |> Event.changeset(%{
          cases: attrs[:cases] || attrs["cases"] || [],
          attachments: attrs[:attachments] || attrs["attachments"] || []
        })
        |> Repo.update!()
      end)

    case result do
      {:ok, event} ->
        {:ok, event}
        |> broadcast(:event_updated)
        |> maybe_request_attachment_variants()

      {:error, _reason} ->
        result
    end
  end

  def subscribe do
    Phoenix.PubSub.subscribe(CaseManager.PubSub, "events")
  end

  def broadcast({:error, changeset}, _change_type), do: {:error, changeset}

  def broadcast({:ok, event}, change_type) do
    event = preload_event_for_broadcast(event)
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

  defp preload_event_for_broadcast(%Event{} = event) do
    Repo.preload(event, [:cases, :user, :attachments])
  end

  defp maybe_request_attachment_variants({:ok, %Event{} = event}) do
    CaseManager.Uploads.request_variant_generation(event.attachments)
    {:ok, event}
  end

  defp maybe_request_attachment_variants({:error, _changeset} = result), do: result
end
