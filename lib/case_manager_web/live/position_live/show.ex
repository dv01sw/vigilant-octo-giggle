defmodule CaseManagerWeb.PositionLive.Show do
  use CaseManagerWeb, :live_view

  alias CaseManager.Positions
  alias CaseManager.Positions.Position

  @impl true
  def resource_module, do: Position

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => _id}, _, socket) do
    position =
      socket.assigns.loaded_resource
      |> Positions.add_shortcode()

    {:noreply,
     socket
     |> assign(:page_title, page_title(socket.assigns.live_action))
     |> assign(:position, position)}
  end

  defp page_title(:show), do: "Show Position"
  defp page_title(:edit), do: "Edit Position"
end
