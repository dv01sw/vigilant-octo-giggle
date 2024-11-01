defmodule CaseManager.Places.Place do
  use Ecto.Schema
  import Ecto.Changeset
  import CaseManager.GeoTools

  schema "places" do
    field :name, :string
    field :country, :string

    field :sar_zone, Ecto.Enum,
      values: [
        :sar1,
        :sar2,
        :sar3
      ]

    field :type, Ecto.Enum, values: [departure: 0, arrival: 1, both: 2]
    field :lat, :decimal, virtual: true
    field :lon, :decimal, virtual: true
    field :pos_geo, Geo.PostGIS.Geometry
  end

  @doc false
  def changeset(place, attrs) do
    place
    |> cast(attrs, [:name, :country, :lat, :lon, :type])
    |> validate_required([:name, :country, :lat, :lon, :type])
    |> fill_pos_geo()
    |> validate_required([:pos_geo])
    |> unique_constraint([:name, :country])
  end

  def fill_pos_geo(changeset) do
    if get_field(changeset, :lat) || get_field(changeset, :lon) do
      put_change(
        changeset,
        :pos_geo,
        geo_point_from_lat_lon(
          get_field(changeset, :lat),
          get_field(changeset, :lon)
        )
      )
    else
      changeset
    end
  end
end
