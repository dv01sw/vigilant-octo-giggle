defmodule CaseManager.Zones do
  import Geo.PostGIS

  @moduledoc """
  The Zones context.
  """

  import Ecto.Query, warn: false
  alias CaseManager.Repo

  alias CaseManager.Zones.Zone

  @doc """
  Returns the list of zones.

  ## Examples

      iex> list_zones()
      [%Zone{}, ...]

  """
  def list_zones do
    Repo.all(Zone) |> populate_wkt_text()
  end

  @doc """
  Gets a single zone.

  Raises `Ecto.NoResultsError` if the Zone does not exist.

  ## Examples

      iex> get_zone!(123)
      %Zone{}

      iex> get_zone!(456)
      ** (Ecto.NoResultsError)

  """
  def get_zone!(id) do
    Repo.get!(Zone, id) |> populate_wkt_text()
  end

  @doc """
  Creates a zone.

  ## Examples

      iex> create_zone(%{field: value})
      {:ok, %Zone{}}

      iex> create_zone(%{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def create_zone(attrs \\ %{}) do
    %Zone{}
    |> Zone.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a zone.

  ## Examples

      iex> update_zone(zone, %{field: new_value})
      {:ok, %Zone{}}

      iex> update_zone(zone, %{field: bad_value})
      {:error, %Ecto.Changeset{}}

  """
  def update_zone(%Zone{} = zone, attrs) do
    zone
    |> Zone.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a zone.

  ## Examples

      iex> delete_zone(zone)
      {:ok, %Zone{}}

      iex> delete_zone(zone)
      {:error, %Ecto.Changeset{}}

  """
  def delete_zone(%Zone{} = zone) do
    Repo.delete(zone)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking zone changes.

  ## Examples

      iex> change_zone(zone)
      %Ecto.Changeset{data: %Zone{}}

  """
  def change_zone(%Zone{} = zone, attrs \\ %{}) do
    Zone.changeset(zone, attrs)
  end

  @doc """
  Populates the virtual `wkt_string` field from the `polygon` geometry field.
  If the polygon is nil, it does nothing.

  ## Examples

      iex> zone = get_zone!(id)
      iex> zone.wkt_string
      "POLYGON(...)"
  """
  def populate_wkt_text(zones) when is_list(zones) do
    Enum.map(zones, &populate_wkt_text/1)
  end

  def populate_wkt_text(%Zone{polygon: nil} = zone) do
    zone
  end

  def populate_wkt_text(%Zone{} = zone) do
    {:ok, wkt} =
      zone.polygon |> Geo.WKT.encode()

    %{zone | wkt_string: wkt}
  end

  @doc """
  Returns all active zones that contain the given geographic point.

  ## Examples

      iex> point = %Geo.Point{coordinates: {10, 20}}
      iex> get_zones_containing_point(point)
      [%Zone{}, ...]
  """
  def get_zones_containing_point(%Geo.Point{} = point) do
    Repo.all(from z in Zone, where: st_contains(z.polygon, ^point), where: z.active == true)
    |> populate_wkt_text()
  end

  @doc """
  Extracts all addresses of a certain type (:to or :cc) from a list of zones into a single comma-separated string.
  Handles emails separated by newlines within a single zone's email field.

  ## Examples
      iex> zone1 = %CaseManager.Zones.Zone{primary_contacts: "a@b.com\\nc@d.com"}
      iex> zone2 = %CaseManager.Zones.Zone{primary_contacts: "e@f.com"}
      iex> get_to_addresses_for_zones([zone1, zone2], :to)
      ["a@b.com", "c@d.com", "e@f.com"]
  """
  def get_addresses_for_zones(nil, _type), do: []

  def get_addresses_for_zones(zones, type) do
    key = if type == :to, do: :primary_contacts, else: :secondary_contacts

    Enum.flat_map(zones, &split_and_trim(Map.get(&1, key)))
    |> Enum.uniq()
  end

  defp split_and_trim(nil), do: []

  defp split_and_trim(string) do
    String.split(string, "\n", trim: true)
    |> Enum.map(&String.trim/1)
  end
end
