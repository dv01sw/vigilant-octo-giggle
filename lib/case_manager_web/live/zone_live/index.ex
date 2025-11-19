defmodule CaseManagerWeb.ZoneLive.Index do
  use CaseManagerWeb, :live_view

  alias CaseManager.Zones
  alias CaseManager.Zones.Zone

  @impl true
  def resource_module, do: Zone

  @impl true
  def mount(_params, _session, socket) do
    {:ok, stream(socket, :zones, Zones.list_zones())}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :edit, %{"id" => id}) do
    socket
    |> assign(:page_title, "Edit Zone")
    |> assign(:zone, Zones.get_zone!(id))
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "New Zone")
    |> assign(:zone, %Zone{})
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "Listing Zones")
    |> assign(:zone, nil)
  end

  @impl true
  def handle_info({CaseManagerWeb.ZoneLive.FormComponent, {:saved, zone}}, socket) do
    {:noreply, stream_insert(socket, :zones, zone)}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    zone = Zones.get_zone!(id)
    {:ok, _} = Zones.delete_zone(zone)

    {:noreply, stream_delete(socket, :zones, zone)}
  end
end
