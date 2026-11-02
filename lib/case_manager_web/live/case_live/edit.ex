defmodule CaseManagerWeb.CaseLive.Edit do
  use CaseManagerWeb, :live_view

  alias CaseManager.Cases
  alias CaseManager.Events
  alias CaseManager.Cases.Case
  alias CaseManager.GeoTools

  import CaseManagerWeb.EventCardComponent
  import CaseManagerWeb.EventHelper

  @impl true
  def resource_module, do: Case

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      CaseManager.Events.subscribe()
      CaseManager.Cases.subscribe()
    end

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => _id}, _, socket) do
    case =
      socket.assigns.loaded_resource
      |> Cases.preload_assoc()
      |> Cases.populate_shortcodes()

    events =
      case.events
      |> Enum.sort_by(& &1.received_at, DateTime)
      |> CaseManager.Repo.preload(:attachments)

    events_count = Enum.count(events)

    {:noreply,
     socket
     |> assign(:page_title, page_title(socket.assigns.live_action))
     |> assign(:case, case)
     |> assign(:case_positions, case_positions_for_map(case))
     |> assign(:assoc_events_counts, events_count)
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
    case =
      updated_case
      |> Cases.preload_assoc()
      |> Cases.populate_shortcodes()

    case_positions = case_positions_for_map(case)

    {:noreply,
     socket
     |> assign(:case, case)
     |> assign(:case_positions, case_positions)
     |> push_event("case_update", %{case_positions: case_positions})}
  end

  def handle_info({:case_updated, _}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info({:event_created, event}, socket) do
    # We only call stream_insert if the received event has a case in cases with the same case_id as the case we are showing
    if Events.event_of_case?(event, socket.assigns.case) do
      socket =
        socket
        |> stream_insert(:assoc_events, event)
        |> increase_event_count()
        |> send_event_flash(event, socket.assigns.current_scope.user.id)

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:event_updated, event}, socket) do
    case = socket.assigns.case

    if is_list(event.cases) &&
         Enum.any?(event.cases, fn assoc_case -> assoc_case.id == case.id end) do
      {:noreply, stream_insert(socket, :assoc_events, event)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({CaseManagerWeb.EventLive.FormSmall, {:saved, event}}, socket) do
    {:noreply,
     socket
     |> put_flash(
       :info,
       if(event.type == "phone_call",
         do: "Phone call created successfully",
         else: "Log entry created successfully"
       )
     )}
  end

  @impl true
  def handle_info({:case_created, _case}, socket) do
    {:noreply, socket}
  end

  defp page_title(:edit), do: "Edit Case"

  defp case_positions_for_map(case) do
    [GeoTools.prepare_case_for_livemap(case)]
  end
end
