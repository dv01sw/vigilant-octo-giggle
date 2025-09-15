defmodule CaseManager.Repo.Migrations.AddAttributes do
  use Ecto.Migration

  def change do
    alter table(:cases) do
      add :boat_attributes, {:array, :string}
    end
  end
end
