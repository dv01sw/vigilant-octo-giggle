defmodule CaseManager.LivePositions.AISPosition do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key false
  schema "ais_positions" do
    field :mmsi, :integer, primary_key: true
    # Actually timestamp is also a primary key, but EctoWatch does not support composite pkeys.
    field :timestamp, :utc_datetime
    field :source, :integer
    field :source_id, :integer
    field :status, :integer
    field :speed, :integer
    field :course, :integer
    field :heading, :integer
    field :pos_geo, Geo.PostGIS.Geometry
    field :inside_target_area, :integer
  end

  @doc false
  def changeset(ais_position, attrs) do
    ais_position
    |> cast(attrs, [
      :mmsi,
      :source,
      :source_id,
      :timestamp,
      :speed,
      :course,
      :heading,
      :status,
      :pos_geo
    ])
    |> validate_required([
      :mmsi,
      :source,
      :source_id,
      :timestamp,
      :pos_geo
    ])
  end
end
