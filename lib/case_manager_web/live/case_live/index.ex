defmodule CaseManagerWeb.CaseLive.Index do
  use CaseManagerWeb, :live_view

  require Logger

  alias CaseManager.Cases
  alias CaseManager.Cases.Case
  import CaseManagerWeb.FlopFilterTools

  @impl true
  def resource_module, do: Case

  @impl true
  def use_stream?(_socket), do: [reset: true, dom_id: &"cases-#{escape_id(&1.id)}"]

  # Overriding here to hide queued cases. If not needed could be removed.
  @impl true
  def base_query(%{params: %{"id" => id}}) do
    Cases.get_query(id)
  end

  def base_query(res_context) do
    Cases.get_cases_list_base_query()
    |> apply_flop_filters(res_context)
  end

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Cases.subscribe()
    {:ok, stream(socket, :loaded_resources, [])}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :edit, %{"id" => _id}) do
    case =
      socket.assigns.loaded_resource
      |> Cases.preload_assoc()
      |> Cases.populate_shortcodes()

    socket
    |> assign(:page_title, "Edit Case")
    |> assign(:case, case)
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "New Case")
    |> assign(:case, %Case{})
  end

  defp apply_action(socket, :index, _params) do
    meta = Process.get(:flop_meta)

    if meta && meta.errors != [] do
      Logger.warning("Invalid filter parameters: #{inspect(meta)}")

      # Reset the parameters to the default values
      push_navigate(socket, to: ~p"/cases")
    else
      socket
      |> assign(:meta, meta)
      |> assign(:page_title, "Listing Cases")
      |> assign(:case, nil)
    end
  end

  @impl true
  def handle_info({:case_created, case}, socket) do
    if can(socket.assigns.current_scope.user) |> read?(case) do
      {:noreply, stream_insert(socket, :loaded_resources, case, at: 0)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:case_updated, case}, socket) do
    if can(socket.assigns.current_scope.user) |> read?(case) do
      {:noreply, stream_insert(socket, :loaded_resources, case)}
    else
      {:noreply, stream_delete(socket, :loaded_resources, case)}
    end
  end

  @impl true
  def handle_info({CaseManagerWeb.CaseForm, {:saved, case}}, socket) do
    if can(socket.assigns.current_scope.user) |> read?(case) do
      {:noreply, stream_insert(socket, :loaded_resources, case)}
    else
      {:noreply, stream_delete(socket, :loaded_resources, case)}
    end
  end

  @impl true
  def handle_event("update-filter", params, socket) do
    params = Map.delete(params, "_target")
    {:noreply, push_patch(socket, to: ~p"/cases?#{params}")}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    case = Cases.get_case!(id)

    if can(socket.assigns.current_scope.user) |> delete?(case) do
      {:ok, _} = Cases.delete_case(case)

      {:noreply, stream_delete(socket, :loaded_resources, case)}
    else
      action_not_allowed(socket, "tried unauthorized delete action on Case")
    end
  end

  # For historical reasons (OneFleet...) case id contains slashes, so we need to escape them because it illegal as a DOM id
  defp escape_id(id) do
    String.replace(id, "/", "")
  end
end
