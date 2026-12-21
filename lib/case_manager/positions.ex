defmodule CaseManager.Positions do
  import CaseManager.GeoTools

  @moduledoc """
  The Positions context.
  """

  import Ecto.Query, warn: false
  alias CaseManager.Repo

  alias CaseManager.Positions.Position

  @doc """
  Returns the list of positions.

  ## Examples

      iex> list_positions()
      [%Position{}, ...]

  """
  def list_positions() do
    Repo.all(Position)
  end

  @doc """
  Returns the list of positions using Flop.

  ## Examples

      iex> list_positions(params)
      [%Position{}, ...]

  """
  def list_positions(params) do
    Flop.validate_and_run(Position, params, for: Position)
  end

  @doc """
  Returns the list of positions for a given case identifier.

  ## Examples

      iex> list_positions_for_case("CASE_00000001")
      [%Position{}, ...]

  """
  def list_positions_for_case(case_id) do
    from(p in Position, where: p.case_id == ^case_id)
    |> Repo.all()
    |> Enum.map(&add_shortcode/1)
  end

  @doc """
  Populates the virtual short code field from the geo_pos.

  ## Examples

      iex> add_shortcode(%Position{})
      %Position{short_code: "ABC123"}

  """
  def add_shortcode(nil), do: nil

  def add_shortcode(%Position{} = position) do
    {lon, lat} = position.pos_geo.coordinates

    position
    |> Map.put(:short_code, number_to_short_string({lat, lon}))
  end

  @doc """
  Gets a single position.

  Raises `Ecto.NoResultsError` if the Position does not exist.

  ## Examples

      iex> get_position!(123)
      %Position{}

      iex> get_position!(456)
      ** (Ecto.NoResultsError)

  """
  def get_position!(id, populate_short_code \\ true)

  def get_position!(id, false = _populate_short_code) do
    Repo.get!(Position, id)
  end

  def get_position!(id, true = _populate_short_code) do
    Repo.get!(Position, id) |> add_shortcode()
  end

  @doc """
  Creates a position and updates the timestamp of the case.

  ## Examples

      iex> create_position(%{field: value})
      {:ok, %Position{}}

      iex> create_position(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  # Ecto.Multi false positive on OTP 28+: https://github.com/elixir-lang/elixir/issues/15391
  @dialyzer {:no_opaque, create_position: 1}
  def create_position(attrs \\ %{}) do
    position_changeset = Position.changeset(%Position{}, attrs)

    Ecto.Multi.new()
    |> Ecto.Multi.insert(:position, position_changeset)
    |> Ecto.Multi.update(
      :case,
      fn %{position: position} ->
        case = Repo.get!(CaseManager.Cases.Case, position.case_id)
        CaseManager.Cases.Case.changeset(case, %{})
      end,
      force: true
    )
    |> Repo.transaction()
    |> case do
      {:ok, %{position: position}} -> {:ok, position}
      {:error, :position, changeset, _changes} -> {:error, changeset}
      {:error, _failed_operation, failed_value, _changes} -> {:error, failed_value}
    end
  end

  @doc """
  Updates a position.

  ## Examples

      iex> update_position(position, %{field: new_value})
      {:ok, %Position{}}

      iex> update_position(position, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_position(%Position{} = position, attrs) do
    position
    |> Position.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a position.

  ## Examples

      iex> delete_position(position)
      {:ok, %Position{}}

      iex> delete_position(position)
      {:error, %Ecto.Changeset{}}

  """
  def delete_position(%Position{} = position) do
    Repo.delete(position)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking position changes.

  ## Examples

      iex> change_position(position)
      %Ecto.Changeset{data: %Position{}}

  """
  def change_position(%Position{} = position, attrs \\ %{}) do
    Position.changeset(position, attrs)
  end
end
