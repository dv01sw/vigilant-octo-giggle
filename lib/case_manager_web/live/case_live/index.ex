defmodule CaseManagerWeb.CaseLive.Index do
  use CaseManagerWeb, :live_view

  require Logger

  alias CaseManager.Cases
  alias CaseManager.Cases.Case
  import CaseManagerWeb.FlopFilterTools
  import CaseManager.Auth.Authorization

  @impl true
  def resource_module, do: Case

  # TODO: We are reusing the results from Permit, but currently
  # not as a stream yet, because we need to transform the list of cases to
  # insert the date seperators. Coming up with a way to insert the date seperators INTO a stream would reduce memory consumption (maybe not a prio)
  @impl true
  def base_query(res_context) do
    if id = res_context.params["id"] do
      CaseManager.Cases.get_query(id)
    else
      params = convert_date_filters(res_context.params)
      CaseManager.Cases.get_cases_list_query(params)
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

  defp apply_action(socket, :index, params) do
    params = convert_date_filters(params)

    flop = Flop.validate(params)
    query = CaseManager.Cases.get_cases_list_base_query()
    results = socket.assigns.loaded_resources

    case flop do
      {:ok, flop_struct} ->
        grouped_cases =
          results
          |> Enum.group_by(&get_key_from_date(&1.occurred_at))
          |> Enum.map(fn {date, case_list} -> %{id: date, case_list: case_list} end)
          |> Enum.sort_by(fn %{id: date} -> date_to_compare_value(date) end, {:desc, Date})

        meta = Flop.meta(query, flop_struct)

        socket
        |> assign(:meta, meta)
        |> stream(:cases, grouped_cases, reset: true)
        |> assign(:page_title, "Listing Cases")
        |> assign(:case, nil)

      {:error, meta} ->
        Logger.warning("Invalid filter parameters: #{inspect(meta)}")

        # Reset the parameters to the default values
        push_navigate(socket, to: ~p"/cases")
    end
  end

  defp date_to_compare_value(:unknown) do
    ~D[9999-12-31]
  end

  defp date_to_compare_value(date) do
    date
  end

  defp get_key_from_date(nil) do
    :unknown
  end

  defp get_key_from_date(date) do
    DateTime.to_date(date)
  end

  defp key_to_string(:unknown) do
    "Unknown date"
  end

  defp key_to_string(date) do
    Date.to_string(date)
  end

  @impl true
  def handle_info({:case_created, _case}, socket) do
    # TODO: Must be rethought to accomodate date grouping
    # {:noreply, stream_insert(socket, :cases, case, at: 0)}
    {:noreply, socket}
  end

  @impl true
  def handle_info({:case_updated, _case}, socket) do
    # TODO: Must be rethought to accomodate date grouping
    # {:noreply, stream_insert(socket, :cases, case, at: 0)}
    {:noreply, socket}
  end

  @impl true
  def handle_info({CaseManagerWeb.CaseForm, {:saved, _case}}, socket) do
    # TODO: Must be rethought to accomodate date grouping
    # {:noreply, stream_insert(socket, :cases, case)}
    {:noreply, socket}
  end

  @impl true
  def handle_event("update-filter", params, socket) do
    params = Map.delete(params, "_target")
    {:noreply, push_patch(socket, to: ~p"/cases?#{params}")}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    if socket.assigns.current_user.role != :readonly do
      case = Cases.get_case!(id)
      {:ok, _} = Cases.delete_case(case)

      # TODO: Must be rethought to accomodate date grouping
      # {:noreply, stream_delete(socket, :cases, case)}
      {:noreply, socket}
    else
      Logger.warning(
        "User #{socket.assigns.current_user.email} tried to delete case, but is a read-only user."
      )

      {:noreply,
       socket
       |> put_flash(:error, "Method not allowed")}
    end
  end

  defp escape_id(id) do
    String.replace(id, "/", "")
  end
end
