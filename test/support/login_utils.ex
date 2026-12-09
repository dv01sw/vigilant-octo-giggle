defmodule(CaseManagerWeb.LoginUtils) do
  import Phoenix.ConnTest
  import Plug.Conn
  use CaseManagerWeb, :verified_routes

  alias CaseManagerWeb.UserAuth
  import CaseManager.AccountsFixtures
  alias CaseManager.Accounts

  @remember_me_cookie "_case_manager_web_user_remember_me"

  def login(context) do
    login_as(context, :user)
  end

  def login_readonly(context) do
    login_as(context, :readonly)
  end

  def login_admin(context) do
    login_as(context, :admin)
  end

  def login_docs(context) do
    login_as(context, :documentation)
  end

  def login_documentation_light(context) do
    login_as(context, :documentation_light)
  end

  def login_ops_admin(context) do
    login_as(context, :ops_admin)
  end

  def login_ops(context) do
    login_as(context, :ops)
  end

  def login_commenter(context) do
    login_as(context, :commenter)
  end

  def login_map_only(context) do
    login_as(context, :map_only)
  end

  def login_as(%{conn: conn}, role) when is_atom(role) do
    do_login(%{role: role}, conn)
  end

  def login_as(%{conn: conn}, attrs) when is_map(attrs) do
    do_login(attrs, conn)
  end

  defp do_login(attrs, conn) do
    user = user_fixture(attrs)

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
