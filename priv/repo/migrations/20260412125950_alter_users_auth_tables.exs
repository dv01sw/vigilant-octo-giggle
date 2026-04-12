defmodule CaseManager.Repo.Migrations.CreateUsersAuthTables do
  use Ecto.Migration

  def change do
    alter table(:users, prefix: "private") do
      modify :confirmed_at, :utc_datetime
    end

    alter table(:users_tokens, prefix: "private") do
      add :authenticated_at, :utc_datetime
    end
  end
end
