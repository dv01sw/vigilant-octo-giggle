defmodule CaseManagerWeb.UserSessionControllerTest do
  use CaseManagerWeb.ConnCase, async: true

  import CaseManager.AccountsFixtures
  alias CaseManager.Accounts

  setup do
    %{user: user_fixture()}
  end

  describe "POST /users/log-in - email and password" do
    test "logs the user in", %{conn: conn, user: user} do
      initial_date = user.last_login_date
      Process.sleep(1100)
      user = set_password(user)

      conn =
        post(conn, ~p"/users/log-in", %{
          "user" => %{"email" => user.email, "password" => valid_user_password()}
        })

      updated_user = Accounts.get_user!(user.id)
      assert DateTime.compare(updated_user.last_login_date, initial_date) == :gt

      assert get_session(conn, :user_token)
      # First redirect is to "/"
      assert redirected_to(conn) == ~p"/"

      # Follow the redirect to the final destination
      conn = recycle(conn)
      conn = get(conn, ~p"/")

      # Check final redirect based on role
      expected_path = if user.role == :map_only, do: ~p"/live-map", else: ~p"/cases"
      assert redirected_to(conn) == expected_path

      # Now do a logged in request and assert on the menu
      conn = recycle(conn)
      conn = get(conn, expected_path)
      response = html_response(conn, 200)
      assert response =~ user.name
      assert response =~ ~p"/users/settings"
      assert response =~ ~p"/users/log-out"
    end

    test "logs the user in with remember me", %{conn: conn, user: user} do
      user = set_password(user)

      conn =
        post(conn, ~p"/users/log-in", %{
          "user" => %{
            "email" => user.email,
            "password" => valid_user_password(),
            "remember_me" => "true"
          }
        })

      assert conn.resp_cookies["_case_manager_web_user_remember_me"]
      assert redirected_to(conn) == ~p"/"
    end

    test "logs the user in with return to", %{conn: conn, user: user} do
      user = set_password(user)

      conn =
        conn
        |> init_test_session(user_return_to: "/foo/bar")
        |> post(~p"/users/log-in", %{
          "user" => %{
            "email" => user.email,
            "password" => valid_user_password()
          }
        })

      assert redirected_to(conn) == "/foo/bar"
      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Welcome back!"
    end

    test "redirects to login page with invalid credentials", %{conn: conn, user: user} do
      conn =
        post(conn, ~p"/users/log-in?mode=password", %{
          "user" => %{"email" => user.email, "password" => "invalid_password"}
        })

      assert Phoenix.Flash.get(conn.assigns.flash, :error) == "Invalid email or password"
      assert redirected_to(conn) == ~p"/users/log-in"
    end

    test "redirects to login page for inactive accounts", %{conn: conn, user: user} do
      user = set_password(user)
      inactive_date = DateTime.utc_now() |> DateTime.add(-91, :day) |> DateTime.truncate(:second)

      {:ok, {user, _expired_tokens}} =
        Accounts.update_user_admin_attrs(user, %{last_login_date: inactive_date})

      refute Accounts.active?(user)

      conn =
        post(conn, ~p"/users/log-in", %{
          "user" => %{"email" => user.email, "password" => valid_user_password()}
        })

      assert Phoenix.Flash.get(conn.assigns.flash, :error) ==
               "Your account has been deactivated, contact an admin"

      assert redirected_to(conn) == ~p"/users/log-in"
      refute get_session(conn, :user_token)
    end
  end

  describe "DELETE /users/log-out" do
    test "logs the user out", %{conn: conn, user: user} do
      conn = conn |> log_in_user(user) |> delete(~p"/users/log-out")
      assert redirected_to(conn) == ~p"/"
      refute get_session(conn, :user_token)
      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Logged out successfully"
    end

    test "succeeds even if the user is not logged in", %{conn: conn} do
      conn = delete(conn, ~p"/users/log-out")
      assert redirected_to(conn) == ~p"/"
      refute get_session(conn, :user_token)
      assert Phoenix.Flash.get(conn.assigns.flash, :info) =~ "Logged out successfully"
    end
  end
end
