defmodule CaseManagerWeb.ApiLoginControllerTest do
  use CaseManagerWeb.ConnCase, async: true

  import Ecto.Query
  alias CaseManager.Accounts
  import CaseManager.AccountsFixtures

  describe "POST /api/login" do
    setup do
      # Create a test user with api_access permission
      user_with_api_access_attrs = %{
        email: "api_user@example.com",
        password: "password12345678",
        name: "API User",
        role: :user,
        permissions: [:api_access]
      }

      {:ok, user_with_api_access} = Accounts.admin_register_user(user_with_api_access_attrs)

      # Create a test user without api_access permission
      user_without_api_access_attrs = %{
        email: "regular_user@example.com",
        password: "password12345678",
        name: "Regular User",
        role: :user,
        permissions: []
      }

      {:ok, user_without_api_access} = Accounts.admin_register_user(user_without_api_access_attrs)

      %{
        user_with_api_access: user_with_api_access,
        user_without_api_access: user_without_api_access
      }
    end

    test "returns api token with valid credentials and api_access permission", %{conn: conn} do
      conn =
        post(conn, ~p"/api/log_in", %{
          email: "api_user@example.com",
          password: "password12345678"
        })

      assert json_response(conn, 200)["data"]["api_token"]
    end

    test "returns unauthorized with valid credentials but without api_access permission", %{
      conn: conn
    } do
      conn =
        post(conn, ~p"/api/log_in", %{
          email: "regular_user@example.com",
          password: "password12345678"
        })

      assert json_response(conn, 401)["error"] == "Invalid credentials"
    end

    test "returns unauthorized with invalid password", %{conn: conn} do
      conn =
        post(conn, ~p"/api/log_in", %{
          email: "api_user@example.com",
          password: "wrongpassword"
        })

      assert json_response(conn, 401)["error"] == "Invalid credentials"
    end

    test "returns unauthorized for inactive accounts", %{conn: conn, user_with_api_access: user} do
      # Set last_login_date to more than 90 days ago
      ninety_one_days_ago =
        DateTime.utc_now() |> DateTime.add(-91, :day) |> DateTime.truncate(:second)

      CaseManager.Repo.update_all(
        from(u in CaseManager.Accounts.User, where: u.id == ^user.id),
        set: [last_login_date: ninety_one_days_ago]
      )

      conn =
        post(conn, ~p"/api/log_in", %{
          email: user.email,
          password: "password12345678"
        })

      assert json_response(conn, 401)["error"] == "Account is inactive"
    end

    test "returns unauthorized with non-existent email", %{conn: conn} do
      conn =
        post(conn, ~p"/api/log_in", %{
          email: "nonexistent@example.com",
          password: "password12345678"
        })

      assert json_response(conn, 401)["error"] == "Invalid credentials"
    end
  end

  describe "POST /api/logout" do
    setup do
      # Create a test user and get their API token
      user_attrs = %{
        email: "test@example.com",
        password: "password12345678",
        name: "Test User",
        role: :user,
        permissions: [:api_access]
      }

      {:ok, user} = Accounts.admin_register_user(user_attrs)
      token = Accounts.create_user_api_token(user)
      %{user: user, api_token: token}
    end

    test "successfully logs out with valid api token", %{conn: conn, api_token: api_token} do
      conn = post(conn, ~p"/api/log_out", %{api_token: api_token})
      assert Accounts.fetch_user_by_api_token(api_token) == :error
      assert json_response(conn, 200)["data"]["message"] == "Logged out"
    end

    test "return 200 when token does not exist", %{conn: conn} do
      conn = post(conn, ~p"/api/log_out", %{api_token: "invalid_token"})
      assert json_response(conn, 200)["data"]["message"] == "Logged out"
    end

    test "returns error with missing api token", %{conn: conn} do
      conn = post(conn, ~p"/api/log_out", %{})
      assert json_response(conn, 200)["error"] == "Failed to log out"
    end
  end

  describe "API Token access restriction" do
    setup %{conn: conn} do
      {:ok, conn: put_req_header(conn, "accept", "application/json")}
    end

    test "API bypass: user without :api_access cannot use API", %{conn: conn} do
      # User with NO permissions
      user = user_fixture(%{role: :user, permissions: []})
      token = Accounts.create_user_api_token(user)

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{token}")
        |> get(~p"/api/cases")

      assert conn.status == 401
    end
  end
end
