defmodule CaseManagerWeb.HealthPlug do
  @moduledoc """
  Answers `GET /healthz` with a plain `ok` for container and load balancer
  health checks.

  It sits at the top of the endpoint, before logging, sessions and the
  router, so probes stay cheap and quiet. It needs no authentication and
  reveals nothing beyond the process being able to serve HTTP: no database
  check, no version.
  """
  @behaviour Plug

  import Plug.Conn

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(%Plug.Conn{method: method, path_info: ["healthz"]} = conn, _opts)
      when method in ["GET", "HEAD"] do
    conn
    |> put_resp_content_type("text/plain")
    |> put_resp_header("cache-control", "no-store")
    |> send_resp(200, "ok")
    |> halt()
  end

  def call(conn, _opts), do: conn
end
