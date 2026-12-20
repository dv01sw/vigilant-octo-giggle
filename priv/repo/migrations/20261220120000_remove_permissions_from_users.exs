defmodule CaseManager.Repo.Migrations.RemovePermissionsFromUsers do
  use Ecto.Migration

  def change do
    alter table(:users, prefix: "private") do
      remove :permissions, {:array, :string}
    end
  end
end
