defmodule CaseManager.Repo.Migrations.RmConfirmationBy do
  use Ecto.Migration

  def change do
    alter table(:cases) do
      remove :confirmation_by
    end
  end
end
