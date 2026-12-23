defmodule CaseManager.Accounts do
  @moduledoc """
  The Accounts context.
  """

  import Ecto.Query, warn: false
  alias CaseManager.Repo

  alias CaseManager.Accounts.{User, UserToken, UserNotifier}

  ## Database getters

  @doc """
  Gets a user by email.

  ## Examples

      iex> get_user_by_email("foo@example.com")
      %User{}

      iex> get_user_by_email("unknown@example.com")
      nil

  """
  def get_user_by_email(email) when is_binary(email) do
    Repo.get_by(User, email: email)
  end

  @doc """
  Gets a user by email and password.

  ## Examples

      iex> get_user_by_email_and_password("foo@example.com", "correct_password")
      %User{}

      iex> get_user_by_email_and_password("foo@example.com", "invalid_password")
      nil

  """
  def get_user_by_email_and_password(email, password)
      when is_binary(email) and is_binary(password) do
    user = Repo.get_by(User, email: email)
    if User.valid_password?(user, password), do: user
  end

  @doc """
  Gets a single user.

  Raises `Ecto.NoResultsError` if the User does not exist.

  ## Examples

      iex> get_user!(123)
      %User{}

      iex> get_user!(456)
      ** (Ecto.NoResultsError)

  """
  def get_user!(id), do: Repo.get!(User, id)

  def get_user(id), do: Repo.get(User, id)

  def users_exist? do
    Repo.exists?(User)
  end

  @doc """
  Updates the last login date for a user. This also reactivates the user if they were inactive.
  """
  def update_last_login(%User{} = user) do
    user
    |> Ecto.Changeset.change(%{last_login_date: DateTime.utc_now() |> DateTime.truncate(:second)})
    |> Repo.update()
  end

  @doc """
  Returns whether a user is active based on their last login date.
  """
  def active?(%User{last_login_date: last_login_date}) do
    days =
      :case_manager
      |> Application.get_env(:security, [])
      |> Keyword.get(:deactivate_accounts_inactivity, 90)

    cutoff = DateTime.add(DateTime.utc_now(), -days, :day)
    DateTime.compare(last_login_date, cutoff) in [:gt, :eq]
  end

  @doc """
  Registers a user by an admin.

  ## Examples

      iex> admin_register_user(%{field: value})
      {:ok, %User{}}

      iex> admin_register_user(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def admin_register_user(attrs) do
    %User{}
    |> User.admin_changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Returns a list of users.

  ## Examples

      iex> list_users()
      [%User{}, ...]

  """
  def list_users do
    Repo.all(User)
  end

  ## Settings

  @doc """
  Checks whether the user is in sudo mode.

  The user is in sudo mode when the last authentication was done no further
  than 20 minutes ago. The limit can be given as second argument in minutes.
  """
  def sudo_mode?(user, minutes \\ -20)

  def sudo_mode?(%User{authenticated_at: ts}, minutes) when is_struct(ts, DateTime) do
    DateTime.after?(ts, DateTime.utc_now() |> DateTime.add(minutes, :minute))
  end

  def sudo_mode?(_user, _minutes), do: false

  @doc """
  Updates the generic settings of the user like name or
  in the future settings

  ## Examples

      iex> update_user_generic_attrs(user, %{name: "John Doe"})
      {:ok, %User{}}

      iex> update_user_generic_attrs(user, %{name: ""})
      {:error, %Ecto.Changeset{}}

  """
  def change_generic_attrs(user, attrs \\ %{}) do
    User.generic_changeset(user, attrs)
  end

  @doc """
  Updates the generic settings of the user like name or
  in the future settings

  ## Examples

      iex> update_user_generic_attrs(user, %{name: "John Doe"})
      {:ok, %User{}}

      iex> update_user_generic_attrs(user, %{name: ""})
      {:error, %Ecto.Changeset{}}

  """
  def update_user_generic_attrs(%User{} = user, attrs) do
    user
    |> User.generic_changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for changing the user email.

  See `CaseManager.Accounts.User.email_changeset/3` for a list of supported options.

  ## Examples

      iex> change_user_email(user)
      %Ecto.Changeset{data: %User{}}

  """
  def change_admin_attrs(user, attrs \\ %{}, opts \\ []) do
    User.admin_changeset(user, attrs, opts)
  end

  @doc """
  Updates any attributes that can be edited by an admin and resets the token.

  Returns a tuple with the updated user, as well as a list of expired tokens.

  ## Examples

    iex> update_user_admin_attrs(user, %{name: "John Doe"})
    {:ok, {%User{}, [...]}}

    iex> update_user_admin_attrs(user, %{password: "tooshort"})
    {:error, %Ecto.Changeset{}}

  """
  def update_user_admin_attrs(%User{} = user, attrs) do
    user
    |> User.admin_changeset(attrs)
    |> update_user_and_delete_all_tokens()
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for changing the user email.

  ## Examples

      iex> change_user_email(user)
      %Ecto.Changeset{data: %User{}}

  """

  def change_user_email(user, attrs \\ %{}, opts \\ []) do
    User.email_changeset(user, attrs, opts)
  end

  @doc """
  Updates the user email using the given token.

  If the token matches, the user email is updated and the token is deleted.
  """
  def update_user_email(user, token) do
    context = "change:#{user.email}"

    Repo.transact(fn ->
      with {:ok, query} <- UserToken.verify_change_email_token_query(token, context),
           %UserToken{sent_to: email} <- Repo.one(query),
           {:ok, user} <- Repo.update(User.email_changeset(user, %{email: email})),
           {_count, _result} <-
             Repo.delete_all(from(UserToken, where: [user_id: ^user.id, context: ^context])) do
        {:ok, user}
      else
        _ -> {:error, :transaction_aborted}
      end
    end)
  end

  @doc ~S"""
  Delivers the update email instructions to the given user.

  ## Examples

      iex> deliver_user_update_email_instructions(user, current_email, &url(~p"/users/settings/confirm-email/#{&1})")
      {:ok, %{to: ..., body: ...}}

  """
  def deliver_user_update_email_instructions(%User{} = user, current_email, update_email_url_fun)
      when is_function(update_email_url_fun, 1) do
    {encoded_token, user_token} = UserToken.build_email_token(user, "change:#{current_email}")

    Repo.insert!(user_token)
    UserNotifier.deliver_update_email_instructions(user, update_email_url_fun.(encoded_token))
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for changing the user password.

  See `CaseManager.Accounts.User.password_changeset/3` for a list of supported options.

  ## Examples

      iex> change_user_password(user)
      %Ecto.Changeset{data: %User{}}

  """
  def change_user_password(user, attrs \\ %{}, opts \\ []) do
    User.password_changeset(user, attrs, opts)
  end

  @doc """
  Updates the user password.

  Returns a tuple with the updated user, as well as a list of expired tokens.

  ## Examples

      iex> update_user_password(user, %{password: ...})
      {:ok, {%User{}, [...]}}

      iex> update_user_password(user, %{password: "too short"})
      {:error, %Ecto.Changeset{}}

  """
  def update_user_password(user, attrs) do
    user
    |> User.password_changeset(attrs)
    |> update_user_and_delete_all_tokens()
  end

  ## Session

  @doc """
  Generates a session token.
  """
  def generate_user_session_token(user) do
    {token, user_token} = UserToken.build_session_token(user)
    Repo.insert!(user_token)
    token
  end

  @doc """
  Gets the user with the given signed token.

  If the token is valid `{user, token_inserted_at}` is returned, otherwise `nil` is returned.
  """
  def get_user_by_session_token(token) do
    {:ok, query} = UserToken.verify_session_token_query(token)
    Repo.one(query)
  end

  @doc """
  Deletes the signed token with the given context.
  """
  def delete_user_session_token(token) do
    Repo.delete_all(from(UserToken, where: [token: ^token, context: "session"]))
    :ok
  end

  ## Token helper

  defp update_user_and_delete_all_tokens(changeset) do
    Repo.transact(fn ->
      lock_user_for_token_revocation(changeset.data.id)

      with {:ok, user} <- Repo.update(changeset) do
        tokens_to_expire = Repo.all_by(UserToken, user_id: user.id)

        Repo.delete_all(from(t in UserToken, where: t.id in ^Enum.map(tokens_to_expire, & &1.id)))

        {:ok, {user, tokens_to_expire}}
      end
    end)
  end

  defp lock_user_for_token_revocation(user_id) do
    # Token inserts take a foreign key lock on the user row.
    Repo.one(from(u in User, where: [id: ^user_id], select: u.id, lock: "FOR UPDATE"))
  end

  ## API

  @doc """
  Creates a new api token for a user.

  The token returned must be saved somewhere safe.
  This token cannot be recovered from the database.
  """
  def create_user_api_token(user) do
    {encoded_token, user_token} = UserToken.build_email_token(user, "api-token")
    Repo.insert!(user_token)
    encoded_token
  end

  @doc """
  Deletes a user api token.
  """
  def delete_user_api_token(token) do
    case UserToken.decode_and_fetch_token(token, "api-token") do
      {:ok, query} -> Repo.delete_all(query)
      _ -> :nothing_to_do
    end

    {:ok, "Deleted any matching tokens"}
  end

  @doc """
  Fetches the user by API token.
  """
  def fetch_user_by_api_token(token) do
    with {:ok, query} <- UserToken.verify_email_token_query(token, "api-token"),
         %User{} = user <- Repo.one(query) do
      {:ok, user}
    else
      _ -> :error
    end
  end

  @doc """
  Deletes a user.

  Returns the deleted user together with its former tokens, so callers can
  disconnect any LiveViews still holding a session for them.
  """
  def delete_user(user) do
    Repo.transact(fn ->
      lock_user_for_token_revocation(user.id)

      expired_tokens = Repo.all_by(UserToken, user_id: user.id)

      with {:ok, user} <- Repo.delete(user) do
        {:ok, {user, expired_tokens}}
      end
    end)
  end
end
