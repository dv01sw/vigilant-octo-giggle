defmodule CaseManager.AdminCLIDatabaseTest do
  use CaseManager.DataCase, async: false

  import Mock

  alias CaseManager.Accounts
  alias CaseManager.AdminCLI

  test "the Mix task forwards help to the administrative CLI" do
    output = ExUnit.CaptureIO.capture_io(fn -> Mix.Tasks.Admin.run(["--help"]) end)
    assert output =~ "admin user"
  end

  test "explains a missing users table and leaves other database failures visible" do
    for {code, outcome} <- [undefined_table: :migration_required, connection_failure: :raise] do
      with_mock Accounts, [:passthrough],
        admin_register_user: fn _attrs ->
          raise %Postgrex.Error{
            postgres: %{
              code: code,
              severity: "ERROR",
              pg_code: "08006",
              message: "test database error"
            }
          }
        end do
        case outcome do
          :migration_required ->
            assert {:error, message} = AdminCLI.create_user(%{})
            assert message =~ "mix ecto.migrate"

          :raise ->
            assert_raise Postgrex.Error, fn -> AdminCLI.create_user(%{}) end
        end
      end
    end
  end
end
