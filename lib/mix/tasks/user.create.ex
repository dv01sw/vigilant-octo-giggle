defmodule Mix.Tasks.User.Create do
  @moduledoc "Interactively create new users, using email, password and role"
  use Mix.Task
  use Ecto.Migration

  @shortdoc "Creates a new user with email, password and role"
  def run(_) do
    Mix.Task.run("app.start")
    Process.sleep(1000)

    IO.puts("USER CREATION")
    name = IO.gets("Enter name: ") |> String.trim()
    email = IO.gets("Enter email: ") |> String.trim()
    password = IO.gets("Enter password (min 14 chars): ") |> String.trim()
    role = IO.gets("Enter role (default: admin): ") |> String.trim() |> String.to_atom() || :admin

    case CaseManager.Accounts.admin_register_user(%{
           name: name,
           email: email,
           password: password,
           role: role
         }) do
      {:ok, user} ->
        IO.puts("User created successfully!")
        IO.puts("ID: #{user.id}")
        IO.puts("Email: #{user.email}")
        IO.puts("Role: #{user.role}")

      {:error, changeset} ->
        IO.puts("Failed to create user:")

        Enum.each(changeset.errors, fn {field, {msg, _}} ->
          IO.puts("#{field}: #{msg}")
        end)
    end
  end
end
