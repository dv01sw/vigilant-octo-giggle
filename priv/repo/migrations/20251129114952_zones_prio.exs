defmodule CaseManager.Repo.Migrations.ZonesPrio do
  use Ecto.Migration

  def change do
    alter table(:zones) do
      add :priority, :int
    end
  end
end
