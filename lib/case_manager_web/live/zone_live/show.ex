defmodule CaseManagerWeb.ZoneLive.Show do
  use CaseManagerWeb, :live_view

  alias CaseManager.Zones
  alias CaseManager.Zones.Zone

  @impl true
  def resource_module, do: Zone

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => _id}, _, socket) do
    zone =
      socket.assigns.loaded_resource
      |> Zones.populate_wkt_text()

    {:noreply,
     socket
     |> assign(:page_title, page_title(socket.assigns.live_action))
     |> assign(:zone, zone)}
  end

  defp page_title(:show), do: "Show Zone"
  defp page_title(:edit), do: "Edit Zone"
end
