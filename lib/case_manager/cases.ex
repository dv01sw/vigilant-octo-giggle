defmodule CaseManager.Cases do
  @moduledoc """
  The Cases context.
  """

  import Ecto.Query, warn: false
  alias CaseManager.Repo

  alias CaseManager.Cases.Case
  alias CaseManager.DeletedCases.DeletedCase
  alias CaseManager.Positions.Position
  import CaseManager.Positions, only: [add_shortcode: 1]

  @doc """
  Returns the list of cases.

  ## Examples

      iex> list_cases()
      [%Case{}, ...]

  """
  def list_cases do
    Repo.all(from c in Case, order_by: [desc: c.created_at])
  end

  @doc """
  Returns the list of cases using Flop or list cases of recent X days, depending on argument

  ## Examples

      iex> list_cases(params)
      [%Case{}, ...]

  """
  def list_cases(max_age_days) when is_integer(max_age_days) do
    cutoff = DateTime.add(DateTime.utc_now(), -max_age_days, :day)
    Repo.all(from c in Case, order_by: [desc: c.created_at], where: c.created_at > ^cutoff)
  end

  def list_cases(params) do
    Flop.validate_and_run(Case, params, for: Case)
  end

  @doc """
  Returns the list of cases where either:
  - The occurred_at timestamp is within the last 48 hours
  - Or there is a position recorded within the last 48 hours

  ## Examples

      iex> list_cases_last_48h()
      [%Case{}, ...]

  """
  def list_cases_last_48h do
    cut_off_time = DateTime.utc_now() |> DateTime.add(-48 * 60 * 60)

    Repo.all(
      from c in Case,
        left_join: p in assoc(c, :positions),
        where: c.occurred_at >= ^cut_off_time and c.status == :open,
        or_where: c.updated_at >= ^cut_off_time and c.status == :open,
        or_where: p.timestamp >= ^cut_off_time and c.status == :open,
        order_by: [desc: c.occurred_at]
    )
    |> Enum.uniq()
  end

  @doc """
  Returns the list of open cases.

  ## Examples

  iex> list_open_cases()
  [%Case{},...]

  """
  def list_open_cases do
    Repo.all(from c in Case, where: c.status == :open, order_by: [desc: c.created_at])
  end

  @doc """
  Gets a single case.

  Raises `Ecto.NoResultsError` if the Case does not exist.
  By default also preloads the events relationship.

  ## Examples

      iex> get_case!(123)
      %Case{}

      iex> get_case!(456)
      ** (Ecto.NoResultsError)

  """
  def get_case!(id, preload \\ true) do
    case =
      Repo.one!(
        from c in Case,
          where: c.id == ^id,
          preload:
            ^if(preload,
              do: Case.get_preload_keys(),
              else: []
            )
      )

    if preload, do: populate_shortcodes(case), else: case
  end

  def preload_assoc(case_or_cases) do
    Repo.preload(case_or_cases, Case.get_preload_keys())
  end

  def list_positions_for_case(case_id) do
    from(p in Position, where: p.case_id == ^case_id)
    |> Repo.all()
    |> Enum.map(&add_shortcode/1)
  end

  defp populate_shortcodes(%Case{} = case) do
    positions = Enum.map(case.positions, &add_shortcode/1)
    Map.put(case, :positions, positions)
  end

  @doc """
  Gets the list of cases based on provided IDs.

  ## Examples

      iex> get_cases([1, 2, 3])
      [%Case{}, %Case{}, %Case{}]

  """
  def get_cases(ids) do
    Repo.all(from c in Case, where: c.id in ^ids)
  end

  @doc """
  Get all cases by the specified name.

  ## Examples

      iex> get_cases_by_name("EB123")
      [%Case{}, ...]

  """
  def get_cases_by_name(name) do
    Repo.all(from c in Case, where: ilike(c.name, ^"%#{name}%"))
  end

  @doc """
  Get a case by the specified name.

  ## Examples

      iex> get_case_by_name!("EB123")
      %Case{}

      iex> get_case_by_name!("EB123")
      ** (Ecto.NoResultsError)
  end
  """
  def get_case_by_name!(name) do
    Repo.one!(from c in Case, where: c.name == ^name)
  end

  @doc """
  Gets a case by on of its URLs or by its internal URL.

  ## Examples

      iex> get_case_by_url("https://example.com/thread123")
      %Case{}

      iex> get_case_by_url("nonexistent")
      nil
  """
  def get_case_by_url(url) do
    Repo.one(
      from c in Case,
        where: ilike(c.urls, ^"%#{url}%") or ilike(c.internal_url, ^"%#{url}%")
    )
  end

  @doc """
  Creates a case.

  ## Examples

      iex> create_case(%{field: value})
      {:ok, %Case{}}

      iex> create_case(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_case(attrs \\ %{}) do
    %Case{}
    |> Case.changeset(attrs)
    |> Repo.insert()
    |> broadcast(:case_created)
  end

  def api_create_case(attrs \\ %{}) do
    %Case{}
    |> Case.api_changeset(attrs)
    |> Repo.insert()
    |> broadcast(:case_created)
  end

  @doc """
  Updates a case.

  ## Examples

      iex> update_case(case, %{field: new_value})
      {:ok, %Case{}}

      iex> update_case(case, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_case(%Case{} = case, attrs) do
    case
    |> Case.changeset(attrs)
    |> Repo.update()
    |> broadcast(:case_updated)
  end

  @doc """
  API: Updates a case, but ensures that the base_updated_at field is present in the attrs and that we don't have a newer case in the db.
  """
  def api_update_case(%Case{} = case, attrs) do
    case
    |> Case.api_update_changeset(attrs)
    |> Repo.update()
    |> broadcast(:case_updated)
  end

  @doc """
  Finds or creates a case based on the params and thread URL.

  ## Examples
      iex> update_or_create_case_by_url(params, "https://example.com/thread123")
      {:ok, %{...params, case_id: "123"}}
  """
  def update_or_create_case_by_url(params, thread_url) do
    # Check if we already have a case with this thread URL
    case get_case_by_url(thread_url) do
      nil ->
        # Set some initial params
        params =
          params
          |> Map.put(:internal_url, thread_url)
          |> Map.put(:status, :open)
          |> Map.put(:occurred_at, params[:occurred_at] || params[:timestamp])

        case create_case(params) do
          {:ok, case} -> {:ok, Map.put(params, :case_id, case.id)}
          error -> error
        end

      existing_case ->
        # Update existing case with new position
        existing_case = preload_assoc(existing_case)

        new_positions =
          params[:positions] ++ Enum.map(existing_case.positions, &Map.from_struct/1)

        insert_params = Map.put(params, :positions, new_positions)

        case update_case(existing_case, insert_params) do
          {:ok, case} -> {:ok, Map.put(params, :case_id, case.id)}
          error -> error
        end
    end
  end

  @doc """
  Deletes a case.

  ## Examples

      iex> delete_case(case)
      {:ok, %Case{}}

      iex> delete_case(case)
      {:error, %Ecto.Changeset{}}

  """
  def delete_case(%Case{} = case) do
    Ecto.Multi.new()
    |> Ecto.Multi.delete(:delete_case, case)
    |> Ecto.Multi.insert(
      :insert_case_in_deleted_table,
      %DeletedCase{id: case.id}
    )
    |> Repo.transaction()
    |> case do
      {:ok, %{delete_case: case, insert_case_in_deleted_table: _}} -> {:ok, case}
      error -> error
    end
  end

  @doc """
  Deletes all cases from the database.
  Returns {:ok, count} where count is the number of cases deleted.

  ## Examples

      iex> delete_all_cases()
      {:ok, 42}

  """
  def delete_all_cases do
    if Application.get_env(:case_manager, :enable_dangerous_delete) do
      {count, _} = Repo.delete_all(Case)
      {:ok, count}
    else
      {:error, :not_allowed}
    end
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking case changes.

  ## Examples

      iex> change_case(case)
      %Ecto.Changeset{data: %Case{}}

  """
  def change_case(%Case{} = case, attrs \\ %{}) do
    Case.changeset(case, attrs)
  end

  def get_pretty_names(case) do
    # Remove years from names
    case.name
    |> String.replace(~r/-\d{4}/, "")
  end

  @doc """
  Extracts the year from the case using different strategies.
  Returns nil if none found.

  ## Example

  iex> get_year(case)
      2024
  """
  def get_year(case) do
    get_year_from_id(case) || get_year_from_occurred(case)
  end

  @doc """
  Extracts the year from the case name.
  Returns nil if the name doesn't contain a year.

  ## Example

      iex> get_year_from_id(case)
      2024

  """
  def get_year_from_id(case) do
    case String.split(case.name, "-") do
      [_, year | _] ->
        case Integer.parse(String.trim(year)) do
          {year, ""} -> year
          _ -> nil
        end

      _ ->
        nil
    end
  end

  @doc """
  Extracts the year from the occurred_at field.

  ## Example

      iex> get_year_from_occurred(case)
      2020

  """
  def get_year_from_occurred(case) do
    case case.occurred_at do
      nil -> nil
      _ -> DateTime.to_date(case.occurred_at).year
    end
  end

  @doc """
  Find cases containing the provided name and return the most recent one.

  ## Examples

      iex> find_most_recent_by_name("EB123")
      %Case{}

      iex> find_most_recent_by_name("nonexistent")
      nil
  """
  def find_most_recent_by_name(name) when is_binary(name) do
    get_cases_by_name(name)
    |> Enum.sort_by(& &1.created_at, {:desc, DateTime})
    |> List.first()
  end

  @doc """
  Get a formatted status string for the case.

  TODO: Replace with gettext
  """
  def get_pretty_status(case) do
    case case.status do
      :open -> "open"
      :closed -> "closed"
      :ready_for_documentation -> "ready for doc"
      _ -> nil
    end
  end

  # credo:disable-for-lines:90 Credo.Check.Refactor.CyclomaticComplexity
  def fill_template_with_case(_case) do
    ""
  end

  @doc """
  Subscribes to changes to the case.
  """
  def subscribe do
    Phoenix.PubSub.subscribe(CaseManager.PubSub, "cases")
  end

  @doc """
  Broadcasts changes to the case.
  """
  def broadcast({:error, changeset}, _change_type), do: {:error, changeset}

  def broadcast({:ok, case}, change_type) do
    Phoenix.PubSub.broadcast(CaseManager.PubSub, "cases", {change_type, case})
    {:ok, case}
  end
end
