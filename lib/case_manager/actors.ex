defmodule CaseManager.Actors do
  @moduledoc """
  The Actors context.
  """

  import Ecto.Query, warn: false
  alias CaseManager.Repo

  alias CaseManager.Actors.Actor

  @doc """
  Returns the list of actors.

  ## Examples

      iex> list_actors()
      [%Actor{}, ...]

  """
  def list_actors do
    Repo.all(Actor)
  end

  def list_outcome_actors do
    outcome_actor_query()
    |> order_by([a], asc: fragment("lower(?)", a.name), asc: a.name)
    |> Repo.all()
  end

  def list_actors_by_names(names) do
    names =
      names
      |> List.wrap()
      |> Enum.map(&to_string/1)
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    from(a in Actor,
      where: a.name in ^names,
      order_by: [asc: a.name]
    )
    |> Repo.all()
  end

  @doc """
  Returns the list of actors using Flop

  ## Examples

      iex> list_actors(params)
      [%Case{}, ...]

  """
  def list_actors(params) do
    Flop.validate_and_run(Actor, params, for: Actor)
  end

  @doc """
  Gets a single actor.

  Return :error if the actor does not exist

  ## Examples

      iex> get_actor(123)
      {:ok, %Actor{}}

      iex> get_actor(456)
      {:error, "Actor not found"}

  """
  def get_actor(id) do
    Repo.get(Actor, id)
  end

  @doc """
  Gets a single actor.

  Raises `Ecto.NoResultsError` if the Actor does not exist.

  ## Examples

      iex> get_actor!(123)
      %Actor{}

      iex> get_actor!(456)
      ** (Ecto.NoResultsError)

  """
  def get_actor!(id), do: Repo.get!(Actor, id)

  @doc """
  Returns a list of actors whose emails match the given email string.

  ## Examples

      iex> get_actors_by_email("mail@example.com")
      [%Actor{}, ...]

  """
  def get_actors_by_email(email) do
    Repo.all(from a in Actor, where: ilike(a.emails, ^"%#{email}%"))
  end

  @doc """
  Creates a actor.

  ## Examples

      iex> create_actor(%{field: value})
      {:ok, %Actor{}}

      iex> create_actor(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_actor(attrs \\ %{}) do
    %Actor{}
    |> Actor.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a actor.

  ## Examples

      iex> update_actor(actor, %{field: new_value})
      {:ok, %Actor{}}

      iex> update_actor(actor, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_actor(%Actor{} = actor, attrs) do
    actor
    |> Actor.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a actor.

  ## Examples

      iex> delete_actor(actor)
      {:ok, %Actor{}}

      iex> delete_actor(actor)
      {:error, %Ecto.Changeset{}}

  """
  def delete_actor(%Actor{} = actor) do
    Repo.delete(actor)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking actor changes.

  ## Examples

      iex> change_actor(actor)
      %Ecto.Changeset{data: %Actor{}}

  """
  def change_actor(%Actor{} = actor, attrs \\ %{}) do
    Actor.changeset(actor, attrs)
  end

  @doc """
  Searches for actors with names similar to the given query using Postgres ILIKE.
  Returns the 10 most closely matching results

  ## Examples

      iex> search_actors("Foobar")
      [%Actor{}, ...]

  """
  def search_actors(query) do
    Actor
    |> search_actors_query(query)
    |> Repo.all()
  end

  def search_outcome_actors(query) do
    outcome_actor_query()
    |> search_actors_query(query)
    |> Repo.all()
  end

  defp search_actors_query(queryable, query) do
    from(a in queryable,
      where: ilike(a.name, ^"%#{query}%"),
      order_by: [
        desc: a.favorite,
        # Put partial matches lower in list
        desc:
          fragment("CASE WHEN lower(?) LIKE lower(?) THEN 1 ELSE 0 END", a.name, ^"#{query}%"),
        asc: fragment("length(?)", a.name)
      ],
      limit: 10
    )
  end

  defp outcome_actor_query do
    outcome_actor_ids = from(case_actor in "cases_actors_outcome", select: case_actor.actor_id)
    from(a in Actor, where: a.id in subquery(outcome_actor_ids))
  end

  @doc """
  Return the available actor union tables
  """
  def available_actor_union_tables do
    [
      :cases_actors_alerted,
      :cases_actors_outcome,
      :cases_actors_other,
      :cases_actors_authorities,
      :cases_actors_disembarked,
      :cases_actors_assisted
    ]
  end

  @doc """
  Merges two actors by updating all CasesActors references to point to the new one
  and deletes the old one using Ecto.Multi.

  ## Examples

      iex> merge_actors(from_actor, into_actor)
      {:ok, %{update_cases_actors: [%CasesActor{}, ...], delete_actor: %Actor{}}}

      iex> merge_actors(from_actor, into_actor)
      {:error, failed_operation, failed_value, changes_so_far}

  """

  def merge_actors(%Actor{} = from, %Actor{} = into) when from.id == into.id,
    do: {:error, "Cannot merge an actor with itself"}

  # sobelow_skip ["DOS.BinToAtom"]
  def merge_actors(%Actor{} = from, %Actor{} = into) do
    multi = Ecto.Multi.new()

    multi =
      available_actor_union_tables()
      |> Enum.reduce(multi, fn table, acc ->
        Ecto.Multi.run(acc, :"update_#{table}", fn repo, _ ->
          {:ok, repo.query!(merge_actor_sql(table), [into.id, from.id])}
        end)
      end)

    multi
    |> Ecto.Multi.delete(:delete_actor, from, stale_error_field: :invalid_delete)
    |> Repo.transaction()
  end

  # Only the constant table names from available_actor_union_tables/0 are
  # interpolated; the actor ids are passed as bind parameters.
  defp merge_actor_sql(table) do
    true = table in available_actor_union_tables()

    """
    INSERT INTO #{table} (case_id, actor_id)
    SELECT case_id, $1::bigint
    FROM #{table}
    WHERE actor_id = $2::bigint
    ON CONFLICT DO NOTHING
    """
  end

  def preload_cases(actor) do
    actor
    |> Repo.preload([
      :cases_where_alerted,
      :cases_where_outcome,
      :cases_where_other,
      :cases_where_authorities,
      :cases_where_disembarked,
      :cases_where_assisted
    ])
  end

  def find_similar_actors do
    # Get all actors and their names
    actors = Repo.all(Actor)

    # Compare each actor with every other actor
    actors
    |> Enum.flat_map(fn actor1 ->
      actors
      |> Enum.filter(fn actor2 ->
        # Avoid duplicate pairs and self-comparison
        # Jaro distance threshold
        actor1.id < actor2.id &&
          String.jaro_distance(actor1.name, actor2.name) > 0.9
      end)
      |> Enum.map(fn actor2 ->
        %{
          left: actor1,
          right: actor2,
          similarity: String.jaro_distance(actor1.name, actor2.name)
        }
      end)
    end)
    |> Enum.sort_by(& &1.similarity, :desc)
  end

  @doc """
  Matches a single actor name with existing actors in the database using partial case-insensitive matching.
  Returns nil if no match is found.

  ## Examples

      iex> match_actor_name("Actor Name")
      %Actor{}

      iex> match_actor_name("Non Existent")
      nil
  """
  def match_actor_name(input_name) when is_binary(input_name) do
    # Get all actors
    actors =
      from(a in Actor)
      |> Repo.all()

    if Enum.empty?(actors) do
      nil
    else
      # Create map of actor names and alternative names to actor IDs
      name_map =
        actors
        |> Enum.flat_map(fn actor ->
          # Start with main name
          main_name = [{String.downcase(actor.name), actor}]

          # Add alternative names if they exist
          alt_names = list_of_alternative_names(actor.alternative_names, actor)

          main_name ++ alt_names
        end)
        |> Map.new()

      closest_match =
        Map.keys(name_map)
        |> Enum.max_by(fn actor_name ->
          String.jaro_distance(actor_name, String.downcase(input_name))
        end)

      if String.jaro_distance(closest_match, String.downcase(input_name)) > 0.85 do
        Map.get(name_map, closest_match)
      else
        nil
      end
    end
  end

  defp list_of_alternative_names(nil, _actor), do: []

  defp list_of_alternative_names(alternative_names, actor) do
    alternative_names
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(fn alt_name -> {String.downcase(alt_name), actor} end)
  end

  @doc """
  Converts comma seperated lists into Actor references

  ## Examples

      iex> match_actor_name("Actor Name")
      %Actor{}

      iex> match_actor_name("Non Existent")
      nil
  """
  def actor_migration_changeset(changeset) do
    changeset
    |> migrate_actors_field(:alerted_by, :actors_alerted)
    |> migrate_actors_field(:actors_involved, :actors_other)
    |> migrate_actors_field(:outcome_actors, :actors_outcome)
    |> migrate_actors_field(:authorities_alerted, :actors_authorities)
    |> migrate_actors_field(:disembarked_by, :actors_disembarked)
  end

  def migrate_actors_field(changeset, source_field, target_field) do
    value = Ecto.Changeset.get_field(changeset, source_field)

    if value do
      actor_names =
        String.split(value, ~r/[,;]/)
        |> Enum.map(&String.trim(&1))
        |> Enum.map(&String.trim(&1, "*"))
        |> Enum.reject(&(&1 == ""))

      if actor_names != [] do
        actors = Enum.map(actor_names, &find_or_create_actor/1)

        existing_actors = Ecto.Changeset.get_field(changeset, target_field)

        merged_actors =
          (existing_actors ++ actors)
          |> Enum.uniq_by(& &1.id)

        Ecto.Changeset.put_assoc(changeset, target_field, merged_actors)
      else
        changeset
      end
    else
      changeset
    end
  end

  defp find_or_create_actor(name) do
    query = from a in CaseManager.Actors.Actor, where: ilike(a.name, ^name)

    case CaseManager.Repo.one(query) do
      nil ->
        {:ok, actor} = CaseManager.Actors.create_actor(%{name: name})
        actor

      actor ->
        actor
    end
  end
end
