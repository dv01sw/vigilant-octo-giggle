defmodule CaseManagerWeb.HealthPlugTest do
  use CaseManagerWeb.ConnCase, async: true

  test "GET /healthz returns ok without authentication", %{conn: conn} do
    conn = get(conn, "/healthz")

    assert response(conn, 200) == "ok"
    assert get_resp_header(conn, "cache-control") == ["no-store"]
    assert [content_type] = get_resp_header(conn, "content-type")
    assert content_type =~ "text/plain"
  end

  test "HEAD /healthz returns 200", %{conn: conn} do
    conn = head(conn, "/healthz")

    assert conn.status == 200
  end

  test "other requests pass through untouched" do
    for {method, path} <- [{"GET", "/healthz/extra"}, {"POST", "/healthz"}, {"GET", "/"}] do
      conn = Plug.Test.conn(method, path) |> CaseManagerWeb.HealthPlug.call([])

      refute conn.halted
      assert conn.state == :unset
    end
  end
end
