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
  def handle_params(%{"id" => _id} = params, _, socket) do
    origin = case_origin(params, socket)

    socket =
      socket
      |> assign(:page_title, page_title(socket.assigns.live_action))
      |> assign(:case_return_path, case_return_path(origin))
      |> assign(:event_show_path, event_path(socket.assigns.loaded_resource, :show, origin))
      |> assign(:event_edit_path, event_path(socket.assigns.loaded_resource, :edit, origin))

    if socket.assigns.live_action == :edit &&
         !EventTypes.editable?(socket.assigns.loaded_resource.type) do
      {:noreply, push_patch(socket, to: socket.assigns.event_show_path)}
    else
      {:noreply, socket}
    end
  end

  defp case_origin(%{"case_id" => case_id, "case_view" => case_view}, socket)
       when case_view in ["edit", "show"] do
    associated_case =
      Enum.find(socket.assigns.loaded_resource.cases, fn associated_case ->
        associated_case.id == case_id
      end)

    if associated_case &&
         can(socket.assigns.current_scope.user) |> read?(associated_case) do
      %{case: associated_case, view: case_view}
    end
  end

  defp case_origin(_params, _socket), do: nil

  defp case_return_path(%{case: associated_case, view: "edit"}),
    do: ~p"/cases/#{associated_case}/show/edit"

  defp case_return_path(%{case: associated_case, view: "show"}),
    do: ~p"/cases/#{associated_case}"

  defp case_return_path(nil), do: nil

  defp event_path(event, action, %{case: associated_case, view: case_view}) do
    query = [case_id: associated_case.id, case_view: case_view]

    case action do
      :show -> ~p"/events/#{event}?#{query}"
      :edit -> ~p"/events/#{event}/show/edit?#{query}"
    end
  end

  defp event_path(event, :show, nil), do: ~p"/events/#{event}"
  defp event_path(event, :edit, nil), do: ~p"/events/#{event}/show/edit"

  defp page_title(:show), do: "Show Event"
  defp page_title(:edit), do: "Edit Event"
end
