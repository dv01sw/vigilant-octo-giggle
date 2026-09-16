defmodule CaseManagerWeb.CaseController do
  use CaseManagerWeb, :controller

  alias CaseManager.Cases
  alias CaseManager.Cases.Case

  @max_age_days 7
  action_fallback CaseManagerWeb.FallbackController

  def index(conn, _params) do
    cases = Cases.list_cases(@max_age_days)
    render(conn, :index, cases: cases)
  end

  def create(conn, %{"case" => case_params}) do
    with {:ok, %Case{} = case} <-
           Cases.api_create_case(conn.assigns.current_scope, case_params) do
      conn
      |> put_status(:created)
      |> put_resp_header("location", ~p"/api/cases/#{case}")
      |> render(:show, case: case)
    end
  end

  def show(conn, %{"id" => id}) do
    case = Cases.get_case!(id)
    render(conn, :show, case: case)
  end

  def update(conn, %{"id" => id, "case" => case_params}) do
    case = Cases.get_case!(id)

    with {:ok, %Case{} = case} <-
           Cases.api_update_case(conn.assigns.current_scope, case, case_params) do
      render(conn, :show, case: case)
    end
  end

  def delete(conn, %{"id" => id}) do
    case = Cases.get_case!(id)

    with {:ok, %Case{}} <- Cases.delete_case(case) do
      send_resp(conn, :no_content, "")
    end
  end

  def delete_all(conn, _params) do
    if Application.get_env(:case_manager, :enable_dangerous_delete) do
      with {:ok, count} <- Cases.delete_all_cases() do
        conn
        |> put_status(:ok)
        |> json(%{deleted: count})
      end
    else
      conn
      |> put_status(:not_found)
      |> json(%{errors: %{detail: "Not Found"}})
    end
  end

  def find_by_name(conn, %{"name" => name}) do
    case Cases.find_most_recent_by_name(name) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{errors: %{detail: "No case found with that name"}})

      case ->
        render(conn, :show, case: case)
    end
  end
end
