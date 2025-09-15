defmodule CaseManager.Repo.Migrations.CreateLivePositionsTables do
  use Ecto.Migration

  def change do
    execute "CREATE EXTENSION IF NOT EXISTS postgis"

    create_if_not_exists table(:adsb_assets) do
      add :icao_code, :string
      add :registration, :string
      add :name, :string
      add :first_seen, :date
      add :last_seen, :date
      add :actor, :string
      add :notes, :string
    end

    create_if_not_exists table(:adsb_positions, primary_key: false) do
      add :icao, :string, primary_key: true
      add :timestamp, :utc_datetime, primary_key: true
      add :callsign, :string
      add :altitude, :float
      add :source_id, :integer
      add :registration, :string
      add :course, :integer
      add :pos_geo, :geometry
    end

    create_if_not_exists table(:ais_ships, primary_key: false) do
      add :mmsi, :integer, primary_key: true
      add :source, :integer, primary_key: true
      add :source_id, :integer, primary_key: true
      add :imo, :integer
      add :name, :string
      add :callsign, :string
      add :type, :integer
    end

    create_if_not_exists table(:ais_positions, primary_key: false) do
      add :mmsi, :integer, primary_key: true
      add :timestamp, :utc_datetime, primary_key: true
      add :source, :integer
      add :source_id, :integer
      add :status, :integer
      add :speed, :integer
      add :course, :integer
      add :heading, :integer
      add :pos_geo, :geometry
      add :inside_target_area, :integer
    end
  end
end
