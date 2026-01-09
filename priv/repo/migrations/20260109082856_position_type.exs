defmodule CaseManager.Repo.Migrations.PositionType do
  use Ecto.Migration

  def change do
    alter table(:case_positions) do
      add :type, :string
    end
  end
end
