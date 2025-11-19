defmodule CaseManagerWeb.CaseLive.Edit do
  use CaseManagerWeb, :live_view

  alias CaseManager.Cases
  alias CaseManager.Cases.Case

  import CaseManagerWeb.EventCardComponent

  @impl true
  def resource_module, do: Case

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      CaseManager.Events.subscribe()
      CaseManager.Cases.subscribe()
    end

    {:ok, socket, layout: {CaseManagerWeb.Layouts, :column}}
  end

  @impl true
  def handle_params(%{"id" => _id}, _, socket) do
    case =
      socket.assigns.loaded_resource
      |> Cases.preload_assoc()
      |> Cases.populate_shortcodes()

    events = case.events |> Enum.sort_by(& &1.received_at, DateTime)

    {:noreply,
     socket
     |> assign(:page_title, page_title(socket.assigns.live_action))
     |> assign(:case, case)
     |> stream(:assoc_events, events)}
  end

  @impl true
  def handle_event("keyup", _, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info({CaseManagerWeb.CaseForm, {:saved, case}}, socket) do
    {:noreply,
     socket
     |> assign(:case, case)}
  end

  @impl true
  def handle_info(
        {:case_updated, %{id: id} = updated_case},
        %{assigns: %{case: %{id: id}}} = socket
      ) do
    {:noreply,
     socket
     |> assign(:case, Cases.preload_assoc(updated_case))}
  end

  def handle_info({:case_updated, _}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info({:case_created, _case}, socket) do
    {:noreply, socket}
  end

  defp page_title(:edit), do: "Edit Case"
end
