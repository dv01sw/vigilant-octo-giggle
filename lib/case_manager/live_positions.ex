defmodule CaseManager.LivePositions do
  @moduledoc """
  The LivePositions context.
  """

  import Ecto.Query, warn: false
  alias CaseManager.LivePositionsRepo

  alias CaseManager.LivePositions.ADSBPosition
  alias CaseManager.LivePositions.AISShip

  @doc """
  Returns the list of adsb_positions.

  ## Examples

      iex> list_adsb_positions()
      [%ADSBPosition{}, ...]

  """
  def list_adsb_positions do
    LivePositionsRepo.all(ADSBPosition)
  end

  @doc """
  Returns the cutoff timestamp for active ADSB positions (6 hours ago).
  """
  def active_cutoff_adsb() do
    DateTime.utc_now() |> DateTime.add(-6 * 60 * 60)
  end

  @doc """
  Returns the cutoff timestamp for ADSB position history (12 hours ago).
  """
  def history_cutoff_adsb() do
    DateTime.utc_now() |> DateTime.add(-12 * 60 * 60)
  end

  @doc """
  Returns the list of ADSB positions from the last 24 hours filtered by inside_target_area.

  ## Examples

      iex> list_recent_adsb_positions(true)
      [%ADSBPosition{}, ...]
  """
  def list_recent_adsb_positions() do
    twelve_hours_ago = history_cutoff_adsb()
    six_hours_ago = active_cutoff_adsb()

    # Get all aircraft active in last 2 hours
    active_aircraft =
      from(p in ADSBPosition,
        where: p.timestamp >= ^six_hours_ago,
        select: p.icao
      )

    # Get all positions from last 24h for those aircraft
    # Exclude OpenSky, was returning bogus data
    from(p in ADSBPosition,
      where:
        p.timestamp >= ^twelve_hours_ago and p.icao in subquery(active_aircraft) and
          p.source_id != 1
    )
    |> LivePositionsRepo.all()
  end

  @doc """
  Gets a single adsb_position by icao and timestamp.

  Raises `Ecto.NoResultsError` if the Adsb position does not exist.

  ## Examples

      iex> get_adsb_position!("ICAO123", ~U[2025-05-08 11:19:00Z])
      %ADSBPosition{}

      iex> get_adsb_position!("ICAO456", ~U[2025-05-08 11:19:00Z])
      ** (Ecto.NoResultsError)

  """
  def get_adsb_position!(icao, timestamp) do
    LivePositionsRepo.get_by!(ADSBPosition, icao: icao, timestamp: timestamp)
  end

  @doc """
  Creates a adsb_position.

  ## Examples

      iex> create_adsb_position(%{field: value})
      {:ok, %ADSBPosition{}}

      iex> create_adsb_position(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_adsb_position(attrs \\ %{}) do
    %ADSBPosition{}
    |> ADSBPosition.changeset(attrs)
    |> LivePositionsRepo.insert()
  end

  @doc """
  Updates a adsb_position.

  ## Examples

      iex> update_adsb_position(adsb_position, %{field: new_value})
      {:ok, %ADSBPosition{}}

      iex> update_adsb_position(adsb_position, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_adsb_position(%ADSBPosition{} = adsb_position, attrs) do
    adsb_position
    |> ADSBPosition.changeset(attrs)
    |> LivePositionsRepo.update()
  end

  @doc """
  Deletes a adsb_position.

  ## Examples

      iex> delete_adsb_position(adsb_position)
      {:ok, %ADSBPosition{}}

      iex> delete_adsb_position(adsb_position)
      {:error, %Ecto.Changeset{}}

  """
  def delete_adsb_position(%ADSBPosition{} = adsb_position) do
    LivePositionsRepo.delete(adsb_position)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking adsb_position changes.

  ## Examples

      iex> change_adsb_position(adsb_position)
      %Ecto.Changeset{data: %ADSBPosition{}}

  """
  def change_adsb_position(%ADSBPosition{} = adsb_position, attrs \\ %{}) do
    ADSBPosition.changeset(adsb_position, attrs)
  end

  alias CaseManager.LivePositions.ADSBAsset

  @doc """
  Returns the list of adsb_assets.

  ## Examples

      iex> list_adsb_assets()
      [%ADSBAsset{}, ...]

  """
  def list_adsb_assets do
    LivePositionsRepo.all(ADSBAsset)
  end

  @doc """
  Gets a single adsb_asset.

  Raises `Ecto.NoResultsError` if the Adsb asset does not exist.

  ## Examples

      iex> get_adsb_asset!(123)
      %ADSBAsset{}

      iex> get_adsb_asset!(456)
      ** (Ecto.NoResultsError)

  """
  def get_adsb_asset!(icao_code), do: LivePositionsRepo.get!(ADSBAsset, icao_code)

  @doc """
  Creates a adsb_asset.

  ## Examples

      iex> create_adsb_asset(%{field: value})
      {:ok, %ADSBAsset{}}

      iex> create_adsb_asset(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_adsb_asset(attrs \\ %{}) do
    %ADSBAsset{}
    |> ADSBAsset.changeset(attrs)
    |> LivePositionsRepo.insert()
  end

  @doc """
  Updates a adsb_asset.

  ## Examples

      iex> update_adsb_asset(adsb_asset, %{field: new_value})
      {:ok, %ADSBAsset{}}

      iex> update_adsb_asset(adsb_asset, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_adsb_asset(%ADSBAsset{} = adsb_asset, attrs) do
    adsb_asset
    |> ADSBAsset.changeset(attrs)
    |> LivePositionsRepo.update()
  end

  @doc """
  Deletes a adsb_asset.

  ## Examples

      iex> delete_adsb_asset(adsb_asset)
      {:ok, %ADSBAsset{}}

      iex> delete_adsb_asset(adsb_asset)
      {:error, %Ecto.Changeset{}}

  """
  def delete_adsb_asset(%ADSBAsset{} = adsb_asset) do
    LivePositionsRepo.delete(adsb_asset)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking adsb_asset changes.

  ## Examples

      iex> change_adsb_asset(adsb_asset)
      %Ecto.Changeset{data: %ADSBAsset{}}

  """
  def change_adsb_asset(%ADSBAsset{} = adsb_asset, attrs \\ %{}) do
    ADSBAsset.changeset(adsb_asset, attrs)
  end

  @doc """
  Returns the list of ais_2_ships.

  ## Examples

      iex> list_ais_2_ships()
      [%AISShip{}, ...]

  """
  def list_ais_2_ships do
    LivePositionsRepo.all(AISShip)
  end

  @doc """
  Gets a single ais_ship by mmsi, source and source_id.

  Raises `Ecto.NoResultsError` if the ais ship does not exist.

  ## Examples

      iex> get_ais_ship!(123456789, 1, 42)
      %AISShip{}

      iex> get_ais_ship!(987654321, 1, 99)
      ** (Ecto.NoResultsError)

  """
  def get_ais_ship!(mmsi, source, source_id) do
    LivePositionsRepo.get_by!(AISShip, mmsi: mmsi, source: source, source_id: source_id)
  end

  @doc """
  Creates a ais_ship.

  ## Examples

      iex> create_ais_ship(%{field: value})
      {:ok, %AISShip{}}

      iex> create_ais_ship(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_ais_ship(attrs \\ %{}) do
    %AISShip{}
    |> AISShip.changeset(attrs)
    |> LivePositionsRepo.insert()
  end

  @doc """
  Updates a ais_ship.

  ## Examples

      iex> update_ais_ship(ais_ship, %{field: new_value})
      {:ok, %AISShip{}}

      iex> update_ais_ship(ais_ship, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_ais_ship(%AISShip{} = ais_ship, attrs) do
    ais_ship
    |> AISShip.changeset(attrs)
    |> LivePositionsRepo.update()
  end

  @doc """
  Deletes a ais_ship.

  ## Examples

      iex> delete_ais_ship(ais_ship)
      {:ok, %AISShip{}}

      iex> delete_ais_ship(ais_ship)
      {:error, %Ecto.Changeset{}}

  """
  def delete_ais_ship(%AISShip{} = ais_ship) do
    LivePositionsRepo.delete(ais_ship)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking ais_ship changes.

  ## Examples

      iex> change_ais_ship(ais_ship)
      %Ecto.Changeset{data: %AISShip{}}

  """
  def change_ais_ship(%AISShip{} = ais_ship, attrs \\ %{}) do
    AISShip.changeset(ais_ship, attrs)
  end

  alias CaseManager.LivePositions.AISPosition

  @doc """
  Returns the list of ais_2_positions.

  ## Examples

      iex> list_ais_2_positions()
      [%AISPosition{}, ...]

  """
  def list_ais_2_positions do
    LivePositionsRepo.all(AISPosition)
  end

  @doc """
  Returns the cutoff timestamp for active AIS positions (4 hours ago).
  """
  def active_cutoff_ais() do
    DateTime.utc_now() |> DateTime.add(-4 * 60 * 60)
  end

  @doc """
  Returns the cutoff timestamp for AIS position history.
  """
  def history_cutoff_ais() do
    DateTime.utc_now() |> DateTime.add(-12 * 60 * 60)
  end

  @doc """
  Returns the cutoff timestamp for AIS position history for NGO vessels.
  """
  def history_cutoff_ais_ngo() do
    DateTime.utc_now() |> DateTime.add(-36 * 60 * 60)
  end

  @doc """
  Returns the list of ais positions from the last 24 hours filtered by inside_target_area.

  ## Examples

      iex> list_recent_ais_positions(1)
      [%AISPosition{}, ...]
  """
  def list_recent_ais_positions(inside_target_area) do
    history_cutoff = history_cutoff_ais()
    active_cutoff = active_cutoff_ais()

    # Get all ships active in last 4 hours
    active_ships =
      from(p in AISPosition,
        where: p.timestamp >= ^active_cutoff,
        select: p.source_id
      )

    # Get all positions from last 12h for those ships
    from(p in AISPosition,
      # TODO: Source currently hardcoded to Marinetraffic
      where:
        p.timestamp >= ^history_cutoff and
          p.inside_target_area == ^inside_target_area and
          p.source_id in subquery(active_ships) and
          p.source == ^1
    )
    |> LivePositionsRepo.all()
    |> Enum.concat(get_ngo_vessel_positions())
  end

  defp get_ngo_vessel_positions do
    ngo_cutoff = history_cutoff_ais_ngo()

    # Get MMSIs of NGO vessels from Actors repo
    ngo_mmsis =
      CaseManager.Repo.all(
        from(a in CaseManager.Actors.Actor,
          where: a.type == :ngo and not is_nil(a.mmsi),
          select: type(fragment("?::integer", a.mmsi), :integer)
        )
      )

    # Get positions for NGO vessels from from LivePositions repo
    from(p in AISPosition,
      where: p.timestamp >= ^ngo_cutoff and p.mmsi in ^ngo_mmsis and p.source == ^1
    )
    |> LivePositionsRepo.all()
  end

  @doc """
  Gets a single ais_position by mmsi and timestamp.

  Raises `Ecto.NoResultsError` if the ais position does not exist.

  ## Examples

      iex> get_ais_position!(1233333212, ~N[2025-05-08 12:13:00])
      %AISPosition{}

      iex> get_ais_position!(0000000000, ~N[2025-05-08 12:13:00])
      ** (Ecto.NoResultsError)

  """
  def get_ais_position!(mmsi, timestamp) do
    LivePositionsRepo.get_by!(AISPosition, mmsi: mmsi, timestamp: timestamp)
  end

  @doc """
  Creates a ais_position.

  ## Examples

      iex> create_ais_position(%{field: value})
      {:ok, %AISPosition{}}

      iex> create_ais_position(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_ais_position(attrs \\ %{}) do
    %AISPosition{}
    |> AISPosition.changeset(attrs)
    |> LivePositionsRepo.insert()
  end

  @doc """
  Updates a ais_position.

  ## Examples

      iex> update_ais_position(ais_position, %{field: new_value})
      {:ok, %AISPosition{}}

      iex> update_ais_position(ais_position, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_ais_position(%AISPosition{} = ais_position, attrs) do
    ais_position
    |> AISPosition.changeset(attrs)
    |> LivePositionsRepo.update()
  end

  @doc """
  Deletes a ais_position.

  ## Examples

      iex> delete_ais_position(ais_position)
      {:ok, %AISPosition{}}

      iex> delete_ais_position(ais_position)
      {:error, %Ecto.Changeset{}}

  """
  def delete_ais_position(%AISPosition{} = ais_position) do
    LivePositionsRepo.delete(ais_position)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking ais_position changes.

  ## Examples

      iex> change_ais_position(ais_position)
      %Ecto.Changeset{data: %AISPosition{}}

  """
  def change_ais_position(%AISPosition{} = ais_position, attrs \\ %{}) do
    AISPosition.changeset(ais_position, attrs)
  end
end
