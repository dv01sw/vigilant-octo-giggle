defmodule CaseManagerWeb.PositionLive.Index do
  use CaseManagerWeb, :live_view

  alias CaseManager.Positions
  alias CaseManager.Positions.Position

  require Logger

  @impl true
  def resource_module, do: Position

  @impl true
  def use_stream?(_socket), do: [reset: true, dom_id: &"positions-#{&1.id}"]

  @impl true
  def mount(_params, _session, socket) do
    {:ok, stream(socket, :loaded_resources, [])}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :edit, %{"id" => _id}) do
    socket
    |> assign(:page_title, "Edit Position")
    |> assign(:position, socket.assigns.loaded_resource)
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "New Position")
    |> assign(:position, %Position{})
  end

  defp apply_action(socket, :index, _params) do
    meta = Process.get(:flop_meta)

    if meta && meta.errors != [] do
      push_navigate(socket, to: ~p"/positions")
    else
      socket
      |> assign(:meta, meta)
      |> assign(:page_title, "Listing Positions")
      |> assign(:position, nil)
    end
  end

  @impl true
  def handle_info({CaseManagerWeb.PositionLive.FormComponent, {:saved, position}}, socket) do
    {:noreply, stream_insert(socket, :loaded_resources, position)}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    position = Positions.get_position!(id)

    if can(socket.assigns.current_scope.user) |> delete?(position) do
      {:ok, _} = Positions.delete_position(position)

      {:noreply, stream_delete(socket, :loaded_resources, position)}
    else
      action_not_allowed(socket, "tried unauthorized delete action on Position")
    end
  end
end
