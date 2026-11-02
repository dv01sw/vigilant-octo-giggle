defmodule CaseManagerWeb.CaseLive.Show do
  use CaseManagerWeb, :live_view

  alias CaseManager.Cases
  alias CaseManager.Events
  alias CaseManager.Events.Event
  alias CaseManager.Cases.Case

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

    positions = case.positions |> Enum.sort_by(& &1.timestamp, DateTime)

    active_templates = CaseManager.MailTemplates.get_active_templates()

    mailto_links =
      for template <- active_templates,
          link = CaseManager.MailTemplates.get_mailto_link(case, template),
          link != nil do
        {template.name, link}
      end

    {:noreply,
     socket
     |> assign(:page_title, page_title(socket.assigns.live_action))
     |> assign(:case, case)
     |> assign(:mailto_links, mailto_links)
     |> stream(:assoc_events, events)
     |> assign(:assoc_events_counts, Enum.count(events))
     |> stream(:assoc_positions, positions)}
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

  defp page_title(:show), do: "Show Case"

  # Add handler for keyboard shortcuts
  @impl true
  def handle_event("key", %{"key" => "e"}, socket) do
    if can(socket.assigns.current_scope.user) |> update?(socket.assigns.case) do
      {:noreply, push_navigate(socket, to: ~p"/cases/#{socket.assigns.case}/show/edit")}
    else
      action_not_allowed(socket, "tried unauthorized shortcut edit action on Case")
    end
  end

  def handle_event("key", _key, socket), do: {:noreply, socket}
end
