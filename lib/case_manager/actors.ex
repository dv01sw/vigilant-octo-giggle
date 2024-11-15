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

  Raises `Ecto.NoResultsError` if the Actor does not exist.

  ## Examples

      iex> get_actor!(123)
      %Actor{}

      iex> get_actor!(456)
      ** (Ecto.NoResultsError)

  """
  def get_actor!(id), do: Repo.get!(Actor, id)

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
    from(a in Actor,
      where: ilike(a.name, ^"#{query}%"),
      order_by: [desc: a.favorite, asc: fragment("length(?)", a.name)],
      limit: 10
    )
    |> Repo.all()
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
  def merge_actors(%Actor{} = from, %Actor{} = into) do
    Ecto.Multi.new()
    |> Ecto.Multi.update_all(
      :update_cases_actors,
      from(ca in "cases_actors", where: ca.actor_id == ^from.id),
      set: [actor_id: into.id]
    )
    |> Ecto.Multi.delete(:delete_actor, from)
    |> Repo.transaction()
  end
end
