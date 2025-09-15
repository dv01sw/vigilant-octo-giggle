defmodule CaseManagerWeb.EventController do
  use CaseManagerWeb, :controller

  alias CaseManager.Events
  alias CaseManager.Events.Event

  action_fallback CaseManagerWeb.FallbackController

  def index(conn, %{"case_id" => case_id}) do
    case_events = Events.list_events_for_case(case_id)
    render(conn, :index, events: case_events)
  end

  def index(conn, _params) do
    events = Events.list_events()
    render(conn, :index, events: events)
  end

  def create(conn, %{"case_id" => case_id, "event" => event_params}) do
    with {:ok, %Event{} = event} <-
           Events.create_event(Map.put(event_params, "cases", case_id)) do
      conn
      |> put_status(:created)
      |> put_resp_header("location", ~p"/api/cases/#{case_id}/events/#{event}")
      |> render(:show, event: event)
    end
  end

  def create(conn, %{"event" => event_params}) do
    with {:ok, %Event{} = event} <- Events.create_event(event_params) do
      conn
      |> put_status(:created)
      |> put_resp_header("location", ~p"/api/events/#{event}")
      |> render(:show, event: event)
    end
  end

  def show(conn, %{"id" => id}) do
    event = Events.get_event!(id)
    render(conn, :show, event: event)
  end

  def update(conn, %{"id" => id, "event" => event_params}) do
    event = Events.get_event!(id)

    with {:ok, %Event{} = event} <- Events.update_event(event, event_params) do
      render(conn, :show, event: event)
    end
  end

  def delete(conn, %{"id" => id}) do
    event = Events.get_event!(id)

    with {:ok, %Event{}} <- Events.delete_event(event) do
      send_resp(conn, :no_content, "")
    end
  end
end
