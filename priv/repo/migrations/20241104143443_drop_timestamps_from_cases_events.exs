defmodule CaseManager.Repo.Migrations.DropTimestampsFromCasesEvents do
  use Ecto.Migration

  def change do
    alter table("cases_events") do
      remove :inserted_at
      remove :updated_at
    end
  end
end
