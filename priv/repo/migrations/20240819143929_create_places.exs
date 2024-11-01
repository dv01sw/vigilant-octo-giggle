defmodule CaseManager.Repo.Migrations.CreatePlaces do
  use Ecto.Migration

  def change do
    create table(:places) do
      add :name, :string
      add :country, :string
      add :sar_zone, :string
      add :pos_geo, :geometry
      add :type, :integer
    end

    alter table(:cases) do
      add :departure_id, references(:places, column: :id)
      add :arrival_id, references(:places, column: :id)
    end

    alter table(:imported_cases) do
      add :arrival_id, references(:places, column: :id, type: :id)
      add :departure_id, references(:places, column: :id, type: :id)
    end

    create unique_index(:places, [:name, :country])
  end
end
