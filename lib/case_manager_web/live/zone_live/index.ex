defmodule CaseManagerWeb.ZoneLive.Index do
  use CaseManagerWeb, :live_view
  import Ecto.Query, warn: false

  alias CaseManager.Zones
  alias CaseManager.Zones.Zone

  @impl true
  def resource_module, do: Zone

  @impl true
  def use_stream?(_socket), do: [dom_id: &"zones-#{&1.id}"]

  @impl true
  def mount(_params, _session, socket) do
    {:ok, stream(socket, :loaded_resources, [])}
  end

  @impl true
  def finalize_query(query, _res_context) do
    query
    |> order_by([z], asc: z.name)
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
    {:noreply, stream_insert(socket, :loaded_resources, zone)}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    zone = Zones.get_zone!(id)

    if can(socket.assigns.current_scope.user) |> delete?(zone) do
      {:ok, _} = Zones.delete_zone(zone)

      {:noreply, stream_delete(socket, :loaded_resources, zone)}
    else
      action_not_allowed(socket, "tried unauthorized delete action on Zone")
    end
  end
end
