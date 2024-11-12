defmodule CaseManager.Repo.Migrations.CreateActors do
  use Ecto.Migration

  def change do
    create table(:actors) do
      add :name, :string, null: false
      add :description, :text
      add :type, :string
      add :favorite, :boolean, default: false, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:actors, [:name])
  end
end
