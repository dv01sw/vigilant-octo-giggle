defmodule CaseManager.Repo.Migrations.AddBoatCondition do
  use Ecto.Migration

  def change do
    alter table(:cases) do
      add :boat_condition, :string
    end
  end
end
