defmodule CaseManager.Tags do
  @moduledoc """
  The Tags context.
  """

  import Ecto.Query, warn: false
  alias CaseManager.Repo

  alias CaseManager.Tags.Tag

  @doc """
  Returns the list of tags.

  ## Examples

      iex> list_tags()
      [%Tag{}, ...]

  """
  def list_tags do
    Repo.all(Tag)
  end

  @doc """
  Gets a single tag.

  Raises `Ecto.NoResultsError` if the Tag does not exist.

  ## Examples

      iex> get_tag!(123)
      %Tag{}

      iex> get_tag!(456)
      ** (Ecto.NoResultsError)

  """
  def get_tag!(id), do: Repo.get!(Tag, id)

  @doc """
  Creates a tag.

  ## Examples

      iex> create_tag(%{field: value})
      {:ok, %Tag{}}

      iex> create_tag(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_tag(attrs \\ %{}) do
    %Tag{}
    |> Tag.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a tag.

  ## Examples

      iex> update_tag(tag, %{field: new_value})
      {:ok, %Tag{}}

      iex> update_tag(tag, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_tag(%Tag{} = tag, attrs) do
    tag
    |> Tag.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a tag.

  ## Examples

      iex> delete_tag(tag)
      {:ok, %Tag{}}

      iex> delete_tag(tag)
      {:error, %Ecto.Changeset{}}

  """
  def delete_tag(%Tag{} = tag) do
    Repo.delete(tag)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking tag changes.

  ## Examples

      iex> change_tag(tag)
      %Ecto.Changeset{data: %Tag{}}

  """
  def change_tag(%Tag{} = tag, attrs \\ %{}) do
    Tag.changeset(tag, attrs)
  end

  @doc """
  Merges two tags by updating all CasesTags references to point to the new one
  and deletes the old one using Ecto.Multi.

  ## Examples

      iex> merge_tags(from_tag, into_tag)
      {:ok, %{update_cases_tags: [%CasesTag{}, ...], delete_tag: %Tag{}}}

      iex> merge_tags(from_tag, into_tag)
      {:error, failed_operation, failed_value, changes_so_far}

  """
  # Ecto.Multi false positive on OTP 28+: https://github.com/elixir-lang/elixir/issues/15391
  @dialyzer {:no_opaque, merge_tags: 2}
  # sobelow_skip ["DOS.BinToAtom"]
  def merge_tags(%Tag{} = from, %Tag{} = into) do
    table = "cases_tags"

    Ecto.Multi.new()
    |> Ecto.Multi.run(:"update_#{table}", fn repo, _ ->
      {:ok,
       repo.query!("""
         INSERT INTO #{table} (case_id, tag_id, inserted_at, updated_at)
         SELECT case_id, #{into.id}, inserted_at, NOW()
         FROM #{table}
         WHERE tag_id = #{from.id}
         ON CONFLICT DO NOTHING
       """)}
    end)
    |> Ecto.Multi.delete(:delete_tag, from, stale_error_field: :invalid_delete)
    |> Repo.transaction()
  end
end
