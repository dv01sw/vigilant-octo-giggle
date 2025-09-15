defmodule CaseManager.Repo.Migrations.RenameItemIdColumn do
  use Ecto.Migration

  def change do
    drop index(:case_positions, [:timestamp, :item_id])

    alter table(:case_positions) do
      add :case_id, references(:cases, on_delete: :delete_all, type: :string)
    end

    execute "UPDATE case_positions SET case_id = item_id"

    alter table(:case_positions) do
      remove :item_id
    end

    create index(:case_positions, [:case_id])
    create unique_index(:case_positions, [:timestamp, :case_id])
  end
end
