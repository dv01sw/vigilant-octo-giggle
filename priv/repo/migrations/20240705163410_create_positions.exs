defmodule CaseManager.Repo.Migrations.CreatePositions do
  use Ecto.Migration

  def up do
    execute "CREATE EXTENSION IF NOT EXISTS postgis"

    create table(:case_positions, primary_key: false) do
      add :id, :text, primary_key: true
      add :item_id, references(:cases, on_delete: :delete_all, type: :string)
      add :altitude, :decimal
      add :course, :decimal
      add :heading, :decimal
      add :source, :text
      add :speed, :decimal
      add :timestamp, :utc_datetime_usec
      add :imported_from, :text
      add :pos_geo, :geometry

      timestamps(type: :utc_datetime)
    end

    create index(:case_positions, [:item_id])
    create unique_index(:case_positions, [:timestamp, :item_id])
  end

  def down do
    drop table(:case_positions)
    execute "DROP EXTENSION IF EXISTS postgis"
  end
end
