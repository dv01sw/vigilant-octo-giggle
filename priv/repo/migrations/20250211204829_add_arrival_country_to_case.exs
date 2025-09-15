defmodule CaseManager.Repo.Migrations.AddArrivalCountryToCase do
  use Ecto.Migration

  def change do
    alter table(:cases) do
      add :arrival_country, :string
    end
  end
end
