defmodule CaseManagerWeb.CaseLive.Dashboard do
  use CaseManagerWeb, :live_view

  require Logger

  alias CaseManager.Cases
  alias CaseManager.Cases.Case

  @impl true
  def resource_module, do: Case

  @impl true
  def base_query(res_context) do
    if id = res_context.params["id"] do
      CaseManager.Cases.get_query(id)
    else
      CaseManager.Cases.open_cases_query()
    end
  end

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Cases.subscribe()
    {:ok, stream(socket, :cases, [])}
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
    cases =
      socket.assigns.loaded_resources
      |> Cases.preload_assoc()

    socket
    |> stream(:cases, cases, reset: true)
    |> assign(:page_title, "Open Cases")
    |> assign(:case, nil)
  end

  @impl true
  def handle_info({:case_created, case}, socket) do
    if case.status == :open do
      case = Cases.preload_assoc(case)
      {:noreply, stream_insert(socket, :cases, case, at: 0)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:case_updated, case}, socket) do
    case = Cases.preload_assoc(case)

    if case.status == :open do
      {:noreply, stream_insert(socket, :cases, case)}
    else
      {:noreply, stream_delete(socket, :cases, case)}
    end
  end

  @impl true
  def handle_info({CaseManagerWeb.CaseForm, {:saved, _case}}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    if socket.assigns.current_user.role != :readonly do
      case = Cases.get_case!(id)
      {:ok, _} = Cases.delete_case(case)
      {:noreply, stream_delete(socket, :cases, case)}
    else
      Logger.warning(
        "User #{socket.assigns.current_user.email} tried to delete case, but is a read-only user."
      )

      {:noreply,
       socket
       |> put_flash(:error, "Method not allowed")}
    end
  end
end
