defmodule CaseManager.Positions.Position do
  use Ecto.Schema
  use Flop.Schema
  import Ecto.Changeset
  import CaseManager.GeoTools

  @types ["DC", "EB", "MR", "Orbit"]

  @flop_options [
    filterable: [:id],
    sortable: [:timestamp],
    default_order: %{
      order_by: [:timestamp],
      order_directions: [:desc, :asc]
    }
  ]

  @primary_key {:id, CaseManager.StringId, autogenerate: true}
  schema "case_positions" do
    field :timestamp, :utc_datetime
    field :speed, :decimal
    field :source, :string
    field :altitude, :decimal
    field :course, :decimal
    field :heading, :decimal

    field :course_type, Ecto.Enum,
      values: [
        :adrift,
        :erratic,
        :stationary,
        :underway
      ]

    field :short_code, :string, virtual: true
    field :lat, :decimal, virtual: true
    field :lon, :decimal, virtual: true
    field :imported_from, :string
    field :type, :string
    field :pos_geo, Geo.PostGIS.Geometry
    belongs_to :case, CaseManager.Cases.Case, foreign_key: :case_id, type: CaseManager.StringId
    belongs_to :involved_actor, CaseManager.Actors.Actor

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(position, attrs) do
    internal_changeset(position, attrs)
    |> validate_required([:case_id])
  end

  def types, do: @types

  def internal_changeset(position, attrs) do
    position
    |> cast(attrs, [
      :altitude,
      :course,
      :course_type,
      :heading,
      :pos_geo,
      :source,
      :speed,
      :timestamp,
      :imported_from,
      :type,
      :involved_actor_id,
      :short_code,
      :case_id,
      :lat,
      :lon
    ])
    |> convert_short_code_to_geo()
    |> fill_pos_geo()
    |> validate_number(:course, greater_than_or_equal_to: 0, less_than_or_equal_to: 360)
    |> validate_number(:heading, greater_than_or_equal_to: 0, less_than_or_equal_to: 360)
    |> validate_number(:speed, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_required([:pos_geo, :timestamp])
    |> assoc_constraint(:case)
    |> assoc_constraint(:involved_actor)
    |> unique_constraint([:timestamp, :case_id])
  end

  def convert_short_code_to_geo(changeset, field_name \\ :short_code) do
    case get_change(changeset, field_name) do
      nil ->
        changeset

      short_code ->
        safe_parse_short_code(changeset, short_code, field_name)
    end
  end

  defp safe_parse_short_code(changeset, short_code, field_name) do
    try do
      {lat, lon} = combined_short_string_to_float(short_code)

      changeset
      |> put_change(:pos_geo, geo_point_from_lat_lon(lat, lon))
    rescue
      _ ->
        add_error(changeset, field_name, "Invalid short code: Use DEG MIN / DEG MIN")
    end
  end

  ## Deduplicate with places
  def fill_pos_geo(changeset) do
    if get_change(changeset, :lat) || get_change(changeset, :lon) do
      put_change(
        changeset,
        :pos_geo,
        geo_point_from_lat_lon(
          get_field(changeset, :lat) || 0.0,
          get_field(changeset, :lon) || 0.0
        )
      )
    else
      changeset
    end
  end
end
