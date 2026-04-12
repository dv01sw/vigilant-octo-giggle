defmodule CaseManagerWeb.HomeController do
  use CaseManagerWeb, :controller

  def index(conn, _params) do
    user = conn.assigns.current_scope.user

    if user.role == :map_only do
      redirect(conn, to: ~p"/live-map")
    else
      redirect(conn, to: ~p"/cases")
    end
  end
end
