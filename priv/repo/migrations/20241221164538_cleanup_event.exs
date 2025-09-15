defmodule CaseManager.Repo.Migrations.CleanupEvent do
  use Ecto.Migration

  def change do
    alter table(:events) do
      remove :edited_at
    end
  end
end
