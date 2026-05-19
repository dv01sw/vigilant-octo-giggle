defmodule CaseManager.Repo.Migrations.EventUserId do
  use Ecto.Migration

  def change do
    alter table(:events) do
      add :user_id, references(:users, prefix: :private, on_delete: :nilify_all)
    end
  end
end
