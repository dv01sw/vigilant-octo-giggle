defmodule CaseManager.Repo.Migrations.AddPermissionsToUsers do
  use Ecto.Migration

  def change do
    alter table(:users, prefix: "private") do
      add :permissions, {:array, :string}
    end
  end
end
