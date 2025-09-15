defmodule CaseManager.Repo.Migrations.DepregionToCountry do
  use Ecto.Migration

  def change do
    rename table(:cases), :departure_region, to: :departure_country
  end
end
