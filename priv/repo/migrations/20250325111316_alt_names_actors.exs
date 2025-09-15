defmodule CaseManager.Repo.Migrations.AltNamesActors do
  use Ecto.Migration

  def change do
    alter table(:actors) do
      add :alternative_names, :text
    end
  end
end
