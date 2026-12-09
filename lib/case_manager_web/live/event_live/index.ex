defmodule CaseManagerWeb.EventLive.Index do
  use CaseManagerWeb, :live_view

  import Ecto.Query, only: [preload: 2]

  alias CaseManager.Events
  alias CaseManager.Events.Event
  alias CaseManager.EventTypes

  import CaseManagerWeb.EventCardComponent

  @impl true
  def resource_module, do: Event

  @impl true
  def use_stream?(_socket), do: [reset: true, dom_id: &"events-#{&1.id}"]

  @impl true
  def base_query(context) do
    super(context)
    |> preload([:user, :attachments])
  end

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Events.subscribe()
    {:ok, stream(socket, :loaded_resources, [])}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :edit, %{"id" => _id}) do
    event = socket.assigns.loaded_resource

    if EventTypes.editable?(event.type) do
      socket
      |> assign(:page_title, "Edit Event")
      |> assign(:event, event)
    else
      push_navigate(socket, to: ~p"/events/#{event}")
    end
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "New Log Entry")
    |> assign(:event, %Event{type: EventTypes.LogEntry.type()})
  end

  defp apply_action(socket, :index, _params) do
    meta = Process.get(:flop_meta)

    if meta && meta.errors != [] do
      push_navigate(socket, to: ~p"/events")
    else
      socket
      |> assign(:meta, meta)
      |> assign(:page_title, "Listing Events")
      |> assign(:event, nil)
    end
  end

  @impl true
  def handle_info({:event_created, event}, socket) do
    if can(socket.assigns.current_scope.user) |> read?(event) do
      {:noreply, stream_insert(socket, :loaded_resources, event, at: 0)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:event_updated, event}, socket) do
    if can(socket.assigns.current_scope.user) |> read?(event) do
      {:noreply, stream_insert(socket, :loaded_resources, event, at: 0)}
    else
      {:noreply, stream_delete(socket, :loaded_resources, event)}
    end
  end

  @impl true
  def handle_info({CaseManagerWeb.EventLive.FormComponent, {:saved, event}}, socket) do
    if can(socket.assigns.current_scope.user) |> read?(event) do
      {:noreply, stream_insert(socket, :loaded_resources, event)}
    else
      {:noreply, stream_delete(socket, :loaded_resources, event)}
    end
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    event = Events.get_event!(id)
    {:ok, _} = Events.delete_event(event)

    {:noreply, stream_delete(socket, :loaded_resources, event)}
  end
end
