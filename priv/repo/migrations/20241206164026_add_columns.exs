defmodule CaseManager.Repo.Migrations.AddColumns do
  use Ecto.Migration

  def change do
    alter table(:cases) do
      add :pob_total_estimated, :boolean
    end
  end
end
