defmodule CaseManagerWeb.PageController do
  use CaseManagerWeb, :controller
  require Logger

  def home(conn, _params) do
    render(conn, :home, layout: false)
  end
end
