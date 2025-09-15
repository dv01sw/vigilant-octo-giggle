defmodule CaseManager.Repo.Migrations.OrigId do
  use Ecto.Migration

  def change do
    alter table(:events) do
      add :source_id, :string
    end

    create unique_index(:events, [:type, :source_id])
  end
end
