defmodule CaseManagerWeb.PassengerLive.Index do
  use CaseManagerWeb, :live_view

  alias CaseManager.Passengers
  alias CaseManager.Passengers.Passenger

  @impl true
  def resource_module, do: Passenger

  @impl true
  def use_stream?(_socket), do: [dom_id: &"passengers-#{&1.id}"]

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :edit, %{"id" => _id}) do
    socket
    |> assign(:page_title, "Edit Passenger")
    |> assign(:passenger, socket.assigns.loaded_resource)
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "New Passenger")
    |> assign(:passenger, %Passenger{})
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "Listing Passengers")
    |> assign(:passenger, nil)
  end

  @impl true
  def handle_info({CaseManagerWeb.PassengerLive.FormComponent, {:saved, passenger}}, socket) do
    {:noreply, stream_insert(socket, :loaded_resources, passenger)}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    passenger = Passengers.get_passenger!(id)
    {:ok, _} = Passengers.delete_passenger(passenger)

    {:noreply, stream_delete(socket, :loaded_resources, passenger)}
  end
end
