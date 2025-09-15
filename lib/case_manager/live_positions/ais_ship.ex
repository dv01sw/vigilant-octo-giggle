defmodule CaseManager.LivePositions.AISShip do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key false
  schema "ais_ships" do
    field :mmsi, :integer, primary_key: true
    field :source, :integer, primary_key: true
    field :source_id, :integer, primary_key: true
    field :imo, :integer
    field :name, :string
    field :callsign, :string
    field :type, :integer
  end

  def changeset(ship, attrs) do
    ship
    |> cast(attrs, [:mmsi, :source, :source_id, :imo, :name, :callsign, :type])
    |> validate_required([:mmsi, :source, :source_id])
    |> unique_constraint([:mmsi, :source, :source_id], name: :ais_shipsx_pkey)
  end
end
