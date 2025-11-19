defmodule CaseManager.Repo.Migrations.CreateZones do
  use Ecto.Migration

  def change do
    create table(:zones) do
      add :name, :string
      add :primary_contacts, :text
      add :secondary_contacts, :text
      add :type, :string
      add :active, :boolean
      add :polygon, :geometry

      timestamps(type: :utc_datetime)
    end
  end
end
