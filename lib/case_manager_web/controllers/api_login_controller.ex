defmodule CaseManagerWeb.ApiLoginController do
  use CaseManagerWeb, :controller

  alias CaseManager.Accounts

  def create(conn, %{"email" => email, "password" => password}) do
    # Verify email and password
    user = Accounts.get_user_by_email_and_password(email, password)

    if user && Enum.member?(user.permissions || [], :api_access) do
      if Accounts.active?(user) do
        # Generate API token
        {:ok, user} = Accounts.update_last_login(user)
        token = Accounts.create_user_api_token(user)
        render(conn, :login, %{api_token: token})
      else
        conn
        |> put_status(:unauthorized)
        |> render(:login, %{error: "Account is inactive"})
      end
    else
      conn
      |> put_status(:unauthorized)
      |> render(:login, %{error: "Invalid credentials"})
    end
  end

  def delete(conn, %{"api_token" => api_token}) do
    result = Accounts.delete_user_api_token(api_token)
    render(conn, :logout, %{result: result})
  end

  def delete(conn, _params) do
    render(conn, :logout, %{result: "Failed to log out"})
  end
end
