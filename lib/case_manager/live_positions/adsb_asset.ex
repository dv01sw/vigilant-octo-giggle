defmodule CaseManager.LivePositions.ADSBAsset do
  use Ecto.Schema
  import Ecto.Changeset

  schema "adsb_assets" do
    field :name, :string
    field :icao_code, :string
    field :registration, :string
    field :first_seen, :date
    field :last_seen, :date
    field :actor, :string
    field :notes, :string
  end

  @doc false
  def changeset(adsb_asset, attrs) do
    adsb_asset
    |> cast(attrs, [:icao_code, :registration, :name, :first_seen, :last_seen, :actor, :notes])
    |> validate_required([
      :icao_code,
      :registration,
      :name,
      :first_seen,
      :last_seen,
      :actor,
      :notes
    ])
  end
end
