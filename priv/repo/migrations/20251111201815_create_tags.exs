defmodule CaseManager.Repo.Migrations.CreateTags do
  use Ecto.Migration

  def change do
    create table(:tags) do
      add :name, :string
      add :comment, :text
      add :color, :text

      timestamps(type: :utc_datetime)
    end
  end
end
