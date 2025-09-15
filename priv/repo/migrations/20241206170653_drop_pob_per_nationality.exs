defmodule CaseManager.Repo.Migrations.DropPobPerNationality do
  use Ecto.Migration

  def change do
    alter table(:cases) do
      remove :pob_per_nationality
    end
  end
end
