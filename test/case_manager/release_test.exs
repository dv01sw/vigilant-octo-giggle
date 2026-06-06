defmodule CaseManager.ReleaseTest do
  use CaseManager.DataCase, async: false

  alias CaseManager.Accounts
  alias CaseManager.Release

  import CaseManager.AccountsFixtures

  describe "bootstrap_first_account/1" do
    test "creates an admin with a generated password when only email is provided" do
      assert {:ok, %{email: "admin@example.com", password: "generated-pass-123"}} =
               Release.bootstrap_first_account(
                 env: %{"FIRST_ACCOUNT_EMAIL" => "admin@example.com"},
                 generate_password_fun: fn -> "generated-pass-123" end,
                 migrate?: false
               )

      assert user = Accounts.get_user_by_email("admin@example.com")
      assert user.role == :admin
      assert Accounts.get_user_by_email_and_password("admin@example.com", "generated-pass-123")
    end

    test "prompts for email when env is missing" do
      assert {:ok, %{email: "prompted@example.com", password: "generated-pass-123"}} =
               Release.bootstrap_first_account(
                 env: %{},
                 prompt_email_fun: fn -> "prompted@example.com" end,
                 generate_password_fun: fn -> "generated-pass-123" end,
                 migrate?: false
               )

      assert Accounts.get_user_by_email("prompted@example.com")
    end

    test "rejects invalid provided passwords" do
      assert {:error, message} =
               Release.bootstrap_first_account(
                 env: %{
                   "FIRST_ACCOUNT_EMAIL" => "admin@example.com",
                   "FIRST_ACCOUNT_PASSWORD" => "admin"
                 },
                 migrate?: false
               )

      assert message =~ "password should be at least 14 character(s)"
      refute Accounts.get_user_by_email("admin@example.com")
    end

    test "refuses to create a bootstrap admin when users already exist" do
      user_fixture()

      assert {:error, "Bootstrap admin creation refused because users already exist."} =
               Release.bootstrap_first_account(
                 env: %{"FIRST_ACCOUNT_EMAIL" => "admin@example.com"},
                 prompt_email_fun: fn -> "admin@example.com" end,
                 generate_password_fun: fn -> "generated-pass-123" end,
                 migrate?: false
               )
    end

    test "fails when email is unavailable" do
      assert {:error, "FIRST_ACCOUNT_EMAIL is required to bootstrap the first account."} =
               Release.bootstrap_first_account(
                 env: %{},
                 prompt_email_fun: fn -> nil end,
                 generate_password_fun: fn -> "generated-pass-123" end,
                 migrate?: false
               )
    end
  end
end
