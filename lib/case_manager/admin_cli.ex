defmodule CaseManager.AdminCLI do
  @moduledoc """
  Administration CLI.
  """
  @app :case_manager

  alias CaseManager.Repo
  alias CaseManager.Accounts
  alias CaseManager.Accounts.User

  @roles Ecto.Enum.values(User, :role)
  @permissions Ecto.Enum.values(User, :permissions)

  @usage """
  Usage:
    admin user create --email EMAIL --name NAME [--password PASSWORD] [--role ROLE] [--permission PERMISSION]
    admin user delete --email EMAIL
    admin user reactivate --email EMAIL
    admin user --help

  Roles: #{Enum.map_join(@roles, ", ", &Atom.to_string/1)}
  Permissions: #{Enum.map_join(@permissions, ", ", &Atom.to_string/1)}
  """

  def main(argv \\ System.argv()) do
    Application.load(@app)
    argv |> run() |> handle_result()
  end

  def run(["user", "create" | args]) do
    with {:ok, opts} <-
           parse_options(args,
             strict: [
               email: :string,
               name: :string,
               password: :string,
               role: :string,
               permission: :string
             ]
           ),
         {:ok, attrs} <- create_attrs(opts),
         {:ok, %User{} = user} <- create_user(attrs) do
      {:ok, format_create_success(user, Map.get(attrs, :generated_password))}
    else
      {:error, %Ecto.Changeset{} = changeset} ->
        {:error, "Failed to create user: #{format_changeset_errors(changeset)}"}

      {:error, message} when is_binary(message) ->
        {:error, message}
    end
  end

  def run(["user", "delete" | args]) do
    with {:ok, email} <- email_arg(args),
         {:ok, %User{} = user} <- delete_user_by_email(email) do
      {:ok, "User deleted successfully.\nID: #{user.id}\nEmail: #{user.email}"}
    else
      {:error, :not_found} -> {:error, "User not found."}
      {:error, message} when is_binary(message) -> {:error, message}
    end
  end

  def run(["user", "reactivate" | args]) do
    with {:ok, email} <- email_arg(args),
         {:ok, %User{} = user} <- reactivate_user_by_email(email) do
      {:ok, "User reactivated successfully.\nID: #{user.id}\nEmail: #{user.email}"}
    else
      {:error, :not_found} -> {:error, "User not found."}
      {:error, message} when is_binary(message) -> {:error, message}
    end
  end

  def run(["user", "--help"]), do: {:ok, String.trim(@usage)}
  def run(["user", "-h"]), do: {:ok, String.trim(@usage)}
  def run(["--help"]), do: {:ok, String.trim(@usage)}
  def run(["-h"]), do: {:ok, String.trim(@usage)}
  def run(_argv), do: {:error, String.trim(@usage)}

  def create_user(attrs) when is_map(attrs) do
    with_repo(fn _repo -> Accounts.admin_register_user(attrs) end)
  rescue
    error in Postgrex.Error ->
      if undefined_table_error?(error) do
        {:error, migrations_required_message()}
      else
        reraise error, __STACKTRACE__
      end
  end

  def delete_user_by_email(email) do
    with {:ok, user} <- fetch_user_by_email(email) do
      with_repo(fn _repo -> Accounts.delete_user(user) end)
    end
  end

  def reactivate_user_by_email(email) do
    with {:ok, user} <- fetch_user_by_email(email) do
      with_repo(fn _repo -> Accounts.update_last_login(user) end)
    end
  end

  def format_changeset_errors(%Ecto.Changeset{} = changeset) do
    changeset
    |> Ecto.Changeset.traverse_errors(fn {message, opts} ->
      Regex.replace(~r/%{(\w+)}/, message, fn _, key ->
        opts
        |> Keyword.get(String.to_existing_atom(key), key)
        |> to_string()
      end)
    end)
    |> Enum.map_join(", ", fn {field, messages} -> "#{field} #{Enum.join(messages, ", ")}" end)
  end

  defp handle_result({:ok, message}) do
    IO.puts(message)
    :ok
  end

  defp handle_result({:error, message}) do
    IO.puts(:stderr, message)
    System.halt(1)
  end

  defp format_create_success(%User{} = user, nil) do
    "User created successfully.\nID: #{user.id}\nEmail: #{user.email}\nRole: #{user.role}"
  end

  defp format_create_success(%User{} = user, generated_password) do
    """
    User created successfully.
    ID: #{user.id}
    Email: #{user.email}
    Role: #{user.role}
    Generated password: #{generated_password}
    """
    |> String.trim()
  end

  defp create_attrs(opts) do
    generated_password = generated_password(opts)

    {:ok,
     %{
       email: option_value(opts, :email),
       name: option_value(opts, :name),
       password: generated_password || option_value(opts, :password),
       role: option_value(opts, :role, "admin"),
       permissions: Keyword.get_values(opts, :permission),
       generated_password: generated_password
     }}
  end

  defp generated_password(opts) do
    case option_value(opts, :password) do
      nil -> generate_password()
      _password -> nil
    end
  end

  defp email_arg(args) do
    with {:ok, opts} <- parse_options(args, strict: [email: :string]),
         do: required_option(opts, :email)
  end

  defp parse_options(args, opts) do
    case OptionParser.parse(args, opts) do
      {parsed, [], []} ->
        {:ok, parsed}

      {_parsed, extras, []} ->
        {:error, "Unexpected arguments: #{Enum.join(extras, " ")}"}

      {_parsed, _extras, invalid} ->
        {:error, "Invalid options: #{format_invalid_options(invalid)}"}
    end
  end

  defp required_option(opts, key) do
    case Keyword.get(opts, key) do
      value when is_binary(value) and value != "" -> {:ok, String.trim(value)}
      _ -> {:error, "Missing required option --#{String.replace(to_string(key), "_", "-")}"}
    end
  end

  defp option_value(opts, key) do
    option_value(opts, key, nil)
  end

  defp option_value(opts, key, default) do
    case Keyword.get(opts, key) do
      nil -> default
      value when is_binary(value) -> String.trim(value)
      value -> value
    end
  end

  defp fetch_user_by_email(email) do
    with_repo(fn _repo ->
      case Accounts.get_user_by_email(String.trim(email)) do
        %User{} = user -> {:ok, user}
        nil -> {:error, :not_found}
      end
    end)
  end

  defp with_repo(fun) do
    if Process.whereis(Repo) do
      fun.(Repo)
    else
      {:ok, result, _apps} = Ecto.Migrator.with_repo(Repo, fun)
      result
    end
  end

  defp generate_password do
    24
    |> :crypto.strong_rand_bytes()
    |> Base.url_encode64(padding: false)
  end

  defp undefined_table_error?(%Postgrex.Error{postgres: %{code: :undefined_table}}), do: true
  defp undefined_table_error?(_error), do: false

  defp migrations_required_message do
    "Users table is missing. Run database migrations first with `/app/bin/migrate` in Docker/release deployments or `mix ecto.migrate` locally, then run this command again."
  end

  defp format_invalid_options(invalid) do
    Enum.map_join(invalid, ", ", fn
      {option, nil} -> option
      {option, value} -> "#{option} #{value}"
    end)
  end
end
