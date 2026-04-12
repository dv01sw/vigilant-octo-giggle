defmodule(CaseManagerWeb.LoginUtils) do
  import Phoenix.ConnTest
  import Plug.Conn
  use CaseManagerWeb, :verified_routes

  alias CaseManagerWeb.UserAuth
  import CaseManager.AccountsFixtures
  alias CaseManager.Accounts

  @remember_me_cookie "_case_manager_web_user_remember_me"

  def login(%{conn: conn}) do
    do_login(:user, conn)
  end

  def login_readonly(%{conn: conn}) do
    do_login(:readonly, conn)
  end

  def login_admin(%{conn: conn}) do
    do_login(:admin, conn)
  end

  def login_docs(%{conn: conn}) do
    do_login(:documentation, conn)
  end

  def login_ops_admin(%{conn: conn}) do
    do_login(:ops_admin, conn)
  end

  def login_ops(%{conn: conn}) do
    do_login(:ops, conn)
  end

  def login_commenter(%{conn: conn}) do
    do_login(:commenter, conn)
  end

  def login_map_only(%{conn: conn}) do
    do_login(:map_only, conn)
  end

  defp do_login(role, conn) do
    user = user_fixture(%{role: role})

    conn =
      conn
      |> Map.replace!(:secret_key_base, CaseManagerWeb.Endpoint.config(:secret_key_base))
      |> init_test_session(%{})

    logged_in_conn =
      conn |> fetch_cookies() |> UserAuth.log_in_user(user, %{"remember_me" => "true"})

    %{value: signed_token} = logged_in_conn.resp_cookies[@remember_me_cookie]
    conn = conn |> put_req_cookie(@remember_me_cookie, signed_token)

    %{user: user, conn: conn}
  end

  def api_login(%{conn: conn}) do
    user = user_fixture(%{role: :user, permissions: [:api_access]})
    token = Accounts.create_user_api_token(user)
    conn = conn |> put_req_header("authorization", "Bearer #{token}")
    %{user: user, conn: conn}
  end
end
