defmodule CaseManagerWeb.EventJSON do
  alias CaseManager.Events.Event

  @doc """
  Renders a list of events.
  """
  def index(%{events: events}) do
    events = CaseManager.Repo.preload(events, :cases)
    %{data: for(event <- events, do: data(event))}
  end

  @doc """
  Renders a single event.
  """
  def show(%{event: event}) do
    event = CaseManager.Repo.preload(event, :cases)
    %{data: data(event)}
  end

  def data(%Event{} = event) do
    %{
      id: event.id,
      title: event.title,
      body: event.body,
      type: event.type,
      from: event.from,
      received_at: event.received_at,
      timestamp: event.timestamp,
      metadata: event.metadata
    }
  end
end
