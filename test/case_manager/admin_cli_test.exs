defmodule CaseManager.AdminCLITest do
  use CaseManager.DataCase, async: true

  alias CaseManager.Accounts
  alias CaseManager.AdminCLI
  alias CaseManager.Repo

  import CaseManager.AccountsFixtures
  import ExUnit.CaptureIO

  describe "user create" do
    test "creates a user from command line options" do
      email = unique_user_email()

      assert {:ok, message} =
               AdminCLI.run([
                 "user",
                 "create",
                 "--email",
                 email,
                 "--name",
                 "CLI User",
                 "--password",
                 valid_user_password(),
                 "--role",
                 "api"
               ])

      assert message =~ "User created successfully"
      assert user = Accounts.get_user_by_email(email)
      assert user.name == "CLI User"
      assert user.role == :api
    end

    test "generates a password when one is not provided" do
      email = unique_user_email()

      assert {:ok, message} =
               AdminCLI.run([
                 "user",
                 "create",
                 "--email",
                 email,
                 "--name",
                 "Generated Password User"
               ])

      assert message =~ "User created successfully"
      assert message =~ "Generated password: "

      [password] = Regex.run(~r/Generated password: (\S+)/, message, capture: :all_but_first)
      assert String.length(password) >= 32
      assert Accounts.get_user_by_email_and_password(email, password)
    end

    test "defaults role to admin" do
      email = unique_user_email()

      assert {:ok, _message} =
               AdminCLI.run([
                 "user",
                 "create",
                 "--email",
                 email,
                 "--name",
                 "CLI User",
                 "--password",
                 valid_user_password()
               ])

      assert %{role: :admin} = Accounts.get_user_by_email(email)
    end

    test "returns changeset errors" do
      assert {:error, message} =
               AdminCLI.run([
                 "user",
                 "create",
                 "--email",
                 "invalid",
                 "--name",
                 "CLI User",
                 "--password",
                 "short",
                 "--role",
                 "admin"
               ])

      assert message =~ "Failed to create user"
      assert message =~ "email must have the @ sign and no spaces"
      assert message =~ "password should be at least 14 character(s)"
    end

    test "lets the changeset reject invalid roles" do
      assert {:error, message} =
               AdminCLI.run([
                 "user",
                 "create",
                 "--email",
                 unique_user_email(),
                 "--name",
                 "CLI User",
                 "--password",
                 valid_user_password(),
                 "--role",
                 "owner"
               ])

      assert message =~ "Failed to create user"
      assert message =~ "role is invalid"
    end

    test "lets the changeset reject missing name" do
      assert {:error, message} =
               AdminCLI.run([
                 "user",
                 "create",
                 "--email",
                 unique_user_email(),
                 "--role",
                 "admin"
               ])

      assert message =~ "Failed to create user"
      assert message =~ "name can't be blank"
    end
  end

  describe "user delete" do
    test "deletes a user by email" do
      user = user_fixture()

      capture_io("y\n", fn ->
        assert {:ok, message} =
                 AdminCLI.run(["user", "delete", "--email", user.email])

        assert message =~ "User deleted successfully"
      end)

      refute Accounts.get_user(user.id)
    end

    test "returns an error when the user does not exist" do
      assert {:error, :not_found} =
               AdminCLI.delete_user_by_email("missing@example.com")

      capture_io("y\n", fn ->
        assert {:error, "User not found."} =
                 AdminCLI.run(["user", "delete", "--email", "missing@example.com"])
      end)
    end

    test "keeps the user when deletion is declined" do
      user = user_fixture()

      capture_io("n\n", fn ->
        assert {:error, _message} = AdminCLI.run(["user", "delete", "--email", user.email])
      end)

      assert Accounts.get_user(user.id)
    end

    test "rejects a deletion request without an email address" do
      assert {:error, message} = AdminCLI.run(["user", "delete"])
      assert message =~ "email"
    end
  end

  describe "user reactivate" do
    test "reactivates a user by email" do
      inactive_date = DateTime.add(DateTime.utc_now(:second), -91, :day)
      user = user_fixture(%{last_login_date: inactive_date})

      assert {:ok, message} =
               AdminCLI.run(["user", "reactivate", "--email", user.email])

      assert message =~ "User reactivated successfully"

      reloaded_user = Repo.reload!(user)
      assert Accounts.active?(reloaded_user)
      assert DateTime.compare(reloaded_user.last_login_date, inactive_date) == :gt
    end

    test "returns an error for an unknown email" do
      assert {:error, :not_found} = AdminCLI.reactivate_user_by_email("missing@example.org")

      assert {:error, message} =
               AdminCLI.run(["user", "reactivate", "--email", "missing@example.org"])

      assert message =~ "not found"
    end
  end

  test "prints usage for help" do
    assert {:ok, usage} = AdminCLI.run(["user", "--help"])
    assert usage =~ "admin user create"
    assert usage =~ "admin user reactivate"
    refute usage =~ "bootstrap"
  end

  test "reports an unknown command" do
    assert {:error, usage} = AdminCLI.run(["unknown"])
    assert usage =~ "admin user"
  end

  test "prints help from the shell entry point" do
    assert capture_io(fn -> assert :ok = AdminCLI.main(["--help"]) end) =~ "admin user"
  end

  test "reports unsupported options and extra arguments" do
    assert {:error, invalid} = AdminCLI.run(["user", "create", "--unknown"])
    assert invalid =~ "--unknown"

    assert {:error, extra} = AdminCLI.run(["user", "create", "extra-argument"])
    assert extra =~ "extra-argument"
  end

  test "supports the abbreviated help flags" do
    assert {:ok, usage} = AdminCLI.run(["--help"])
    assert AdminCLI.run(["-h"]) == {:ok, usage}
    assert AdminCLI.run(["user", "-h"]) == {:ok, usage}
  end

  test "reactivation without an email reports the missing option" do
    assert {:error, message} = AdminCLI.run(["user", "reactivate"])
    assert message =~ "--email"
  end

  test "the shell entry point prints an invalid command error and exits unsuccessfully" do
    paths = :code.get_path() |> Enum.map(&List.to_string/1)
    args = Enum.flat_map(paths, &["-pa", &1])

    assert {output, 1} =
             System.cmd("elixir", args ++ ["-e", "CaseManager.AdminCLI.main([\"unknown\"])"],
               stderr_to_stdout: true
             )

    assert output =~ "admin user"
  end
end
