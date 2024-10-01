defmodule CaseManager.Positions.Position do
  use Ecto.Schema
  import Ecto.Changeset
  import CaseManager.GeoTools

  @derive {
    Flop.Schema,
    filterable: [:id],
    sortable: [:timestamp],
    default_order: %{
      order_by: [:timestamp],
      order_directions: [:desc, :asc]
    }
  }

  @primary_key {:id, CaseManager.StringId, autogenerate: true}
  schema "case_positions" do
    field :timestamp, :utc_datetime
    field :speed, :decimal
    field :source, :string
    field :altitude, :decimal
    field :course, :decimal
    field :heading, :decimal
    field :short_code, :string, virtual: true
    field :imported_from, :string
    field :pos_geo, Geo.PostGIS.Geometry
    belongs_to :case, CaseManager.Cases.Case, foreign_key: :item_id, type: CaseManager.StringId

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(position, attrs) do
    position
    |> cast(attrs, [
      :altitude,
      :course,
      :heading,
      :pos_geo,
      :source,
      :speed,
      :timestamp,
      :imported_from,
      :short_code,
      :item_id
    ])
    |> convert_short_code_to_geo()
    |> validate_number(:course, greater_than_or_equal_to: 0, less_than_or_equal_to: 360)
    |> validate_number(:heading, greater_than_or_equal_to: 0, less_than_or_equal_to: 360)
    |> validate_number(:speed, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_required([:pos_geo, :timestamp])
    |> unique_constraint([:timestamp, :item_id])
  end

  def convert_short_code_to_geo(changeset) do
    case get_change(changeset, :short_code) do
      nil ->
        changeset

      short_code ->
        safe_parse_short_code(changeset, short_code)
    end
  end

  defp safe_parse_short_code(changeset, short_code) do
    try do
      {lat, lon} = combined_short_string_to_float(short_code)

      changeset
      |> put_change(:pos_geo, geo_point_from_lat_lon(lat, lon))
    rescue
      _ ->
        add_error(changeset, :short_code, "Invalid short code: Use DEG MIN / DEG MIN")
    end
  end
end
