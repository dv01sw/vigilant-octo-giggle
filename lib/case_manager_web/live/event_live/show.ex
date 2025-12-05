defmodule CaseManagerWeb.EventLive.Show do
  use CaseManagerWeb, :live_view
  import Ecto.Query, only: [preload: 2]

  alias CaseManager.Events.Event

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
    {:noreply,
     socket
     |> assign(:page_title, page_title(socket.assigns.live_action))}
  end

  defp page_title(:show), do: "Show Event"
  defp page_title(:edit), do: "Edit Event"
end
