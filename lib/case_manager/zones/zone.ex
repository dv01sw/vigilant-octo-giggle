defmodule CaseManager.Zones.Zone do
  use Ecto.Schema
  import Ecto.Changeset

  schema "zones" do
    field :name, :string
    field :primary_contacts, :string
    field :secondary_contacts, :string
    field :polygon, Geo.PostGIS.Geometry
    field :active, :boolean
    field :wkt_string, :string, virtual: true
    field :priority, :integer

    field :type, Ecto.Enum,
      values: [
        :srr,
        :fir,
        :other
      ]

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(zone, attrs) do
    zone
    |> cast(attrs, [
      :name,
      :wkt_string,
      :active,
      :type,
      :primary_contacts,
      :secondary_contacts,
      :priority
    ])
    |> validate_required([:name, :wkt_string])
    |> put_polygon_from_wkt()
  end

  defp put_polygon_from_wkt(changeset) do
    case get_change(changeset, :wkt_string) do
      nil ->
        changeset

      wkt when is_binary(wkt) ->
        Geo.WKT.decode(wkt)

        case Geo.WKT.decode(wkt) do
          {:ok, geom} ->
            geom = %{geom | srid: 4326}

            put_change(changeset, :polygon, geom)

          {:error, _reason} ->
            add_error(changeset, :wkt_string, "Invalid format!")
        end
    end
  end
end
