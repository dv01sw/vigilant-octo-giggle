defmodule CaseManager.Repo.Migrations.UserColumns do
  use Ecto.Migration

  def change do
    alter table(:users, prefix: :private) do
      add :last_login_date, :utc_datetime, null: false, default: fragment("NOW()")
      add :color, :string
    end
  end
end
