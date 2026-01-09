defmodule CaseManager.Cases do
  @moduledoc """
  The Cases context.
  """

  import Ecto.Query, warn: false
  alias CaseManager.Repo

  alias CaseManager.Cases.Case
  alias CaseManager.Events.Event
  alias CaseManager.DeletedCases.DeletedCase
  alias CaseManager.Positions.Position
  import CaseManager.Positions, only: [add_shortcode: 1]

  require Logger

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
    base_query = get_cases_list_base_query()
    Flop.validate_and_run(base_query, params, for: Case)
  end

  def get_cases_empty_query() do
    from c in Case, limit: 0
  end

  def get_cases_list_base_query() do
    from c in Case, where: c.status != :queued, order_by: [{:desc, :occurred_at}]
  end

  def get_cases_list_query(params) do
    base_query = from c in Case, where: c.status != :queued, order_by: [{:desc, :occurred_at}]

    case Flop.validate(params) do
      {:ok, flop} -> Flop.query(base_query, flop)
      {:error, error} -> {:error, error}
    end
  end

  def open_cases_query do
    from c in Case, where: c.status == :open, order_by: [desc: c.created_at]
  end

  @doc """
  Returns the list of open cases.

  ## Examples

      iex> list_open_cases()
      [%Case{}, ...]

  """
  def list_open_cases do
    Repo.all(open_cases_query())
    |> preload_assoc()
  end

  defp queue_order_by(), do: [:chat_date, :occurred_at]

  defp base_query_document() do
    from(c in Case,
      where: c.status in [:open, :ready_for_documentation, :queued]
    )
  end

  defp base_query_review() do
    from(c in Case, where: c.status == :ready_for_review)
  end

  defp base_query(:document), do: base_query_document()
  defp base_query(:review), do: base_query_review()

  def get_cases_queue_base_query(type, year, month) do
    start_date = Date.new!(year, month, 1)
    end_date = start_date |> Date.end_of_month()

    start_datetime = DateTime.new!(start_date, Time.new!(0, 0, 0))
    end_datetime = DateTime.new!(end_date, Time.new!(23, 59, 59))

    from(c in base_query(type),
      where: c.occurred_at >= ^start_datetime,
      where: c.occurred_at <= ^end_datetime
    )
  end

  def get_cases_queue_query(type, year, month, params) do
    full_query = get_cases_queue_base_query(type, year, month)

    params = Map.put(params, "order_by", queue_order_by())

    case Flop.validate(params) do
      {:ok, flop} -> Flop.query(full_query, flop)
      {:error, error} -> {:error, error}
    end
  end

  @doc """
  Gets the next case for the given queue type in the order as displayed in the overview

  ## Examples

      iex> get_next_case(case, :document)
      %Case{}

  """
  def get_next_case(%Case{} = case, type, year, month) do
    encoded_cursor =
      Flop.Cursor.get_cursor_from_node(
        case,
        queue_order_by()
      )
      |> Flop.Cursor.encode()

    next_params =
      %{after: encoded_cursor, order_by: queue_order_by(), first: 1}

    case Flop.validate_and_run(get_cases_queue_base_query(type, year, month), next_params,
           for: Case
         ) do
      {:ok, {[next_item], _meta}} ->
        next_item

      _other ->
        nil
    end
  end

  def count_cases_to_document_by_month do
    base_query =
      from c in Case, where: c.status in [:open, :ready_for_documentation, :queued]

    from(c in base_query,
      group_by: [
        fragment("date_trunc('month', ?)", c.occurred_at)
      ],
      select: {
        fragment("date_trunc('month', ?)::date", c.occurred_at),
        count(c.id)
      },
      order_by: [
        desc: fragment("date_trunc('month', ?)", c.occurred_at)
      ]
    )
    |> Repo.all()
  end

  def count_cases_to_review_by_month do
    base_query = from c in Case, where: c.status == :ready_for_review

    from(c in base_query,
      group_by: [
        fragment("date_trunc('month', ?)", c.occurred_at)
      ],
      select: {
        fragment("date_trunc('month', ?)::date", c.occurred_at),
        count(c.id)
      },
      order_by: [
        desc: fragment("date_trunc('month', ?)", c.occurred_at)
      ]
    )
    |> Repo.all()
  end

  @doc """
  Returns the list of cases where either:
  - The occurred_at timestamp is within the last 24 hours
  - Or there is a position recorded within the last 24 hours

  ## Examples

      iex> list_current_cases()
      [%Case{}, ...]

  """
  def list_current_cases do
    cut_off_time = DateTime.utc_now() |> DateTime.add(-24 * 60 * 60)

    Repo.all(
      from c in Case,
        left_join: p in assoc(c, :positions),
        where: c.occurred_at >= ^cut_off_time and c.status == :open,
        or_where: p.timestamp >= ^cut_off_time and c.status == :open,
        order_by: [desc: c.occurred_at]
    )
    |> Enum.uniq()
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
      Repo.one!(get_query(id, preload))

    if preload,
      do: populate_shortcodes(case),
      else: case
  end

  def get_query(id, preload \\ true) do
    from c in Case,
      where: c.id == ^id,
      preload:
        ^if(preload,
          do: Case.get_preload_keys(),
          else: []
        )
  end

  def preload_assoc(case_or_cases) do
    Repo.preload(case_or_cases, Case.get_preload_keys())
  end

  def list_positions_for_case(case_id) do
    from(p in Position, where: p.case_id == ^case_id)
    |> Repo.all()
    |> Enum.map(&add_shortcode/1)
  end

  def populate_shortcodes(%Case{} = case) do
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
  Get a case by the specified name/name combinations (precise matching).

  ## Examples

      iex> get_case_by_name!("EB0123-2025")
      %Case{}

      iex> get_case_by_name!("EB0123-2025")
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
  Updates a cases and completely replaces the attached events.
  """
  def update_case_with_events(%Case{} = case, events) do
    case
    |> Case.changeset(%{})
    |> Ecto.Changeset.put_assoc(:events, get_or_insert_events(events))
    |> Repo.update()
    |> broadcast(:case_updated)
  end

  defp get_or_insert_events(events_attrs) do
    Enum.map(events_attrs, fn event_attrs ->
      %Event{}
      |> Event.changeset(event_attrs)
      |> Repo.insert(on_conflict: :replace_all, conflict_target: [:type, :source_id])
      |> case do
        {:ok, event} ->
          event

        {:error, msg} ->
          Logger.error("Could not store event: #{inspect(msg)}")
      end
    end)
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
        existing_positions = Enum.map(existing_case.positions, &Map.from_struct/1)

        new_positions =
          merge_positions_by_timestamp(existing_positions, params[:positions])

        insert_params = Map.put(params, :positions, new_positions)

        case update_case(existing_case, insert_params) do
          {:ok, case} -> {:ok, Map.put(params, :case_id, case.id)}
          error -> error
        end
    end
  end

  def merge_positions_by_timestamp(existing, new_or_updates) do
    # Convert existing to a map keyed by timestamp
    existing_map = Map.new(existing, &{&1.timestamp, &1})

    merged_map =
      Enum.reduce(new_or_updates, existing_map, fn new_pos, acc ->
        insert_or_update_position_in_map(acc, new_pos)
      end)

    Map.values(merged_map)
  end

  defp insert_or_update_position_in_map(position_map, new_pos) do
    case Map.get(position_map, new_pos.timestamp) do
      nil ->
        Map.put(position_map, new_pos.timestamp, new_pos)

      existing_pos ->
        updated_pos =
          new_pos
          |> Map.put(:id, existing_pos.id)

        Map.put(position_map, new_pos.timestamp, updated_pos)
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

  def get_assignable_case_statuses() do
    Ecto.Enum.values(CaseManager.Cases.Case, :status) |> Enum.filter(&(&1 != :queued))
  end

  @doc """
  Gets the last known position (LKP) of a case.
  This is assumed to be the first position in the list of positions associated with the case.
  The positions are sorted by timestamp when fetched in `get_case!/2`.

  Returns a `Position` struct or `nil` if the case has no positions.

  ## Examples

      iex> get_lkp_of_case(case_with_positions)
      %CaseManager.Positions.Position{}

      iex> get_lkp_of_case(case_without_positions)
      nil
  """
  def get_lkp_of_case(%Case{} = case) do
    Repo.preload(case, :positions)
    |> Map.get(:positions, [])
    |> Enum.sort_by(& &1.timestamp)
    |> List.last()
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
