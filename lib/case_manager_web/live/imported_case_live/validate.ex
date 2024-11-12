defmodule CaseManagerWeb.ImportedCaseLive.Validate do
  use CaseManagerWeb, :live_view

  alias CaseManager.ImportedCases
  alias CaseManager.Cases.Case
  alias CaseManager.Cases

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket, layout: {CaseManagerWeb.Layouts, :autocolumn}}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :import, %{"id" => id}) do
    imported_case = ImportedCases.get_imported_case!(id)
    title = "Validate Row #{imported_case.row}"

    next_case =
      ImportedCases.get_next_case_after(imported_case)

    next_url =
      if next_case && next_case.id != imported_case.id,
        do: ~p"/imported_cases/#{next_case.id}/validate#imported_case-modal-content",
        else: ~p"/imported_cases"

    new_case = %Case{}

    # Run the data quality tools here
    # We keep the plain text actors in the imported_case and
    # only generate the relationships when validating the case.
    # This avoids having to manage 4+ new tables for imported_cases
    changeset =
      Cases.change_case(new_case, Map.from_struct(imported_case))
      |> CaseManager.DataQualityTools.actor_migration_changeset()

    socket
    |> assign(:page_title, title)
    |> assign(:imported_case, imported_case)
    |> assign(:case, new_case)
    |> assign(:changeset, changeset)
    |> assign(:next_url, next_url)
  end

  @impl true

  def handle_event("delete", %{"imported_id" => id}, socket) do
    ImportedCases.get_imported_case!(id)
    |> ImportedCases.delete_imported_case()

    {:noreply, socket |> push_navigate(to: ~p"/imported_cases")}
  end

  def handle_event("keyup", %{"key" => "Escape"}, socket) do
    {:noreply, socket |> push_navigate(to: ~p"/imported_cases")}
  end

  def handle_event("keyup", %{"key" => _}, socket) do
    {:noreply, socket}
  end
end
