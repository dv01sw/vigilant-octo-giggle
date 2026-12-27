defmodule CaseManagerWeb.FallbackControllerTest do
  use CaseManagerWeb.ConnCase, async: true

  alias CaseManagerWeb.FallbackController

  test "an absent record produces the JSON not-found response", %{conn: conn} do
    conn = Phoenix.Controller.put_format(conn, "json")

    assert %{"errors" => _} =
             conn |> FallbackController.call({:error, :not_found}) |> json_response(404)
  end

  test "a closed upstream connection returns a bad-gateway response", %{conn: conn} do
    conn = Phoenix.Controller.put_format(conn, "json")
    response_conn = FallbackController.call(conn, :closed)
    assert json_response(response_conn, 502)
  end
end
