defmodule CaseManagerWeb.FallbackController do
  @moduledoc """
  Translates controller action results into valid `Plug.Conn` responses.

  See `Phoenix.Controller.action_fallback/1` for more details.
  """
  use CaseManagerWeb, :controller

  @impl true
  # This clause handles errors returned by Ecto's insert/update/delete.
  def call(conn, {:error, %Ecto.Changeset{} = changeset}) do
    conn
    |> put_status(:unprocessable_entity)
    |> put_view(json: CaseManagerWeb.ChangesetJSON)
    |> render(:error, changeset: changeset)
  end

  # This clause is an example of how to handle resources that cannot be found.
  def call(conn, {:error, :not_found}) do
    conn
    |> put_status(:not_found)
    |> put_view(html: CaseManagerWeb.ErrorHTML, json: CaseManagerWeb.ErrorJSON)
    |> render(:"404")
  end

  # Happens when Mattermost attachment proxy fails
  def call(conn, :closed) do
    conn
    |> put_status(:bad_gateway)
    |> put_view(html: CaseManagerWeb.ErrorHTML, json: CaseManagerWeb.ErrorJSON)
    |> render(:"500")
  end
end
