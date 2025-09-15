defmodule CaseManager.Repo.Migrations.AddFieldsToActors do
  use Ecto.Migration

  def change do
    alter table(:actors) do
      add :asset_of_interest, :boolean
      add :mmsi, :string, size: 16
      add :icao, :string, size: 16
      add :call_signs, :text
    end

    create unique_index(:actors, [:icao])
    create unique_index(:actors, [:mmsi])
  end
end
