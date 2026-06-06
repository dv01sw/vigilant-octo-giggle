defmodule CaseManager.Release do
  @moduledoc """
  Used for executing DB release tasks when run in production without Mix
  installed.
  """
  @app :case_manager
  @bootstrap_env_keys ~w(FIRST_ACCOUNT_EMAIL FIRST_ACCOUNT_PASSWORD)

  import Ecto.Query, only: [from: 2]

  alias CaseManager.Accounts.User

  def migrate do
    load_app()

    for repo <- repos() do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end
  end

  def rollback(repo, version) do
    load_app()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
  end

  def bootstrap_first_account do
    case bootstrap_first_account([]) do
      {:ok, %{email: email, password: nil}} ->
        IO.puts("Bootstrap admin created successfully for #{email}.")

      {:ok, %{email: email, password: password}} ->
        IO.puts("Bootstrap admin created successfully for #{email}.")
        IO.puts("Generated password: #{password}")

      {:error, message} ->
        IO.puts(:stderr, message)
        System.halt(1)
    end
  end

  def bootstrap_first_account(opts) when is_list(opts) do
    load_app()

    env = Keyword.get(opts, :env, current_bootstrap_env())
    migrate? = Keyword.get(opts, :migrate?, true)
    prompt_email_fun = Keyword.get(opts, :prompt_email_fun, &prompt_email/0)
    generate_password_fun = Keyword.get(opts, :generate_password_fun, &generate_password/0)

    with_bootstrap_env_cleared(fn ->
      if migrate? do
        migrate()
      end

      IO.puts("==============================")
      IO.puts("Bootstrapping first account...")
      IO.puts("==============================")

      email =
        env
        |> Map.get("FIRST_ACCOUNT_EMAIL")
        |> normalize_env_value()
        |> case do
          nil -> prompt_email_fun.()
          value -> value
        end
        |> normalize_env_value()

      password =
        env
        |> Map.get("FIRST_ACCOUNT_PASSWORD")
        |> normalize_env_value()
        |> case do
          nil -> generate_password_fun.()
          value -> value
        end
        |> normalize_env_value()

      with {:ok, email} <-
             require_value(
               email,
               "FIRST_ACCOUNT_EMAIL is required to bootstrap the first account."
             ),
           {:ok, password} <-
             require_value(
               password,
               "FIRST_ACCOUNT_PASSWORD is empty and a password could not be generated."
             ),
           {:ok, generated?} <- password_generated?(env),
           {:ok, _user} <- create_bootstrap_user(email, password) do
        {:ok, %{email: email, password: if(generated?, do: password)}}
      else
        {:error, {:invalid, changeset}} ->
          {:error,
           "Failed to create bootstrap admin: #{format_changeset_errors(changeset.errors)}"}

        {:error, message} when is_binary(message) ->
          {:error, message}
      end
    end)
  end

  defp repos do
    Application.fetch_env!(@app, :ecto_repos)
  end

  defp load_app do
    Application.load(@app)
  end

  defp create_bootstrap_user(email, password) do
    {:ok, result, _apps} =
      Ecto.Migrator.with_repo(CaseManager.Repo, fn repo ->
        count = repo.one(from(user in User, select: count(user.id)))

        if count > 0 do
          {:error, "Bootstrap admin creation refused because users already exist."}
        else
          insert_bootstrap_user(repo, email, password)
        end
      end)

    result
  end

  defp current_bootstrap_env do
    Map.new(@bootstrap_env_keys, fn key -> {key, System.get_env(key)} end)
  end

  defp with_bootstrap_env_cleared(fun) do
    original_env = current_bootstrap_env()

    Enum.each(@bootstrap_env_keys, &System.delete_env/1)

    try do
      fun.()
    after
      Enum.each(original_env, fn
        {key, nil} -> System.delete_env(key)
        {key, value} -> System.put_env(key, value)
      end)
    end
  end

  defp require_value(nil, message), do: {:error, message}
  defp require_value(value, _message), do: {:ok, value}

  defp password_generated?(env) do
    {:ok, is_nil(normalize_env_value(Map.get(env, "FIRST_ACCOUNT_PASSWORD")))}
  end

  defp prompt_email do
    case IO.gets("Enter first admin email: ") do
      data when is_binary(data) -> String.trim(data)
      _ -> nil
    end
  end

  defp generate_password do
    24
    |> :crypto.strong_rand_bytes()
    |> Base.url_encode64(padding: false)
  end

  defp normalize_env_value(nil), do: nil

  defp normalize_env_value(value) when is_binary(value) do
    value
    |> String.trim()
    |> case do
      "" -> nil
      trimmed -> trimmed
    end
  end

  defp format_changeset_errors(errors) do
    %Ecto.Changeset{errors: errors}
    |> Ecto.Changeset.traverse_errors(fn {message, opts} ->
      Regex.replace(~r/%{(\w+)}/, message, fn _, key ->
        opts
        |> Keyword.get(String.to_existing_atom(key), key)
        |> to_string()
      end)
    end)
    |> Enum.map_join(", ", fn {field, messages} -> "#{field} #{Enum.join(messages, ", ")}" end)
  end

  defp insert_bootstrap_user(repo, email, password) do
    changeset =
      User.bootstrap_admin_changeset(%User{}, %{
        email: email,
        password: password
      })

    case repo.insert(changeset) do
      {:ok, user} -> {:ok, user}
      {:error, changeset} -> {:error, {:invalid, changeset}}
    end
  end
end
