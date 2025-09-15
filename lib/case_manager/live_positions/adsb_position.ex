defmodule CaseManager.LivePositions.ADSBPosition do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key false
  schema "adsb_positions" do
    field :timestamp, :utc_datetime, primary_key: true
    field :callsign, :string
    field :altitude, :float
    field :source_id, :integer
    field :registration, :string
    field :course, :integer
    field :pos_geo, Geo.PostGIS.Geometry

    belongs_to :asset, CaseManager.LivePositions.ADSBAsset,
      foreign_key: :icao,
      references: :icao_code,
      type: :string
  end

  @doc false
  def changeset(adsb_position, attrs) do
    adsb_position
    |> cast(attrs, [
      :icao,
      :timestamp,
      :callsign,
      :altitude,
      :source_id,
      :registration,
      :course,
      :pos_geo
    ])
    |> validate_required([:icao, :timestamp, :altitude, :source_id, :pos_geo])
    |> unique_constraint([:icao, :timestamp], name: :adsb_positions_pkey)
  end
end
