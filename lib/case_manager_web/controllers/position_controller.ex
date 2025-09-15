defmodule CaseManagerWeb.PositionController do
  use CaseManagerWeb, :controller

  alias CaseManager.Positions
  alias CaseManager.Positions.Position

  action_fallback CaseManagerWeb.FallbackController

  def index(conn, %{"case_id" => case_id}) do
    case_positions = Positions.list_positions_for_case(case_id)
    render(conn, :index, case_positions: case_positions)
  end

  def index(conn, _params) do
    case_positions = Positions.list_positions()
    render(conn, :index, case_positions: case_positions)
  end

  def create(conn, %{"case_id" => case_id, "position" => position_params}) do
    with {:ok, %Position{} = position} <-
           Positions.create_position(Map.put(position_params, "case_id", case_id)) do
      conn
      |> put_status(:created)
      |> put_resp_header("location", ~p"/api/cases/#{case_id}/positions/#{position}")
      |> render(:show, position: position)
    end
  end

  def create(conn, %{"position" => position_params}) do
    with {:ok, %Position{} = position} <- Positions.create_position(position_params) do
      conn
      |> put_status(:created)
      |> put_resp_header("location", ~p"/api/positions/#{position}")
      |> render(:show, position: position)
    end
  end

  def show(conn, %{"id" => id}) do
    position = Positions.get_position!(id)
    render(conn, :show, position: position)
  end

  def update(conn, %{"id" => id, "position" => position_params}) do
    position = Positions.get_position!(id)

    with {:ok, %Position{} = position} <- Positions.update_position(position, position_params) do
      render(conn, :show, position: position)
    end
  end

  def delete(conn, %{"id" => id}) do
    position = Positions.get_position!(id)

    with {:ok, %Position{}} <- Positions.delete_position(position) do
      send_resp(conn, :no_content, "")
    end
  end
end
