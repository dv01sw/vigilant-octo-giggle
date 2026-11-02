defmodule CaseManagerWeb.EventLive.Show do
  use CaseManagerWeb, :live_view
  import Ecto.Query, only: [preload: 2]

  alias CaseManager.Events.Event
  alias CaseManager.EventTypes

  @impl true
  def resource_module, do: Event

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def base_query(context) do
    super(context)
    |> preload([:cases, :user, :attachments])
  end

  @impl true
  def handle_params(%{"id" => _id}, _, socket) do
    socket = assign(socket, :page_title, page_title(socket.assigns.live_action))

    if socket.assigns.live_action == :edit &&
         !EventTypes.editable?(socket.assigns.loaded_resource.type) do
      {:noreply, push_patch(socket, to: ~p"/events/#{socket.assigns.loaded_resource}")}
    else
      {:noreply, socket}
    end
  end

  defp page_title(:show), do: "Show Event"
  defp page_title(:edit), do: "Edit Event"
end
