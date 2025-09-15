defmodule CaseManager.Repo.Migrations.DropColumns do
  use Ecto.Migration

  def change do
    alter table(:cases) do
      remove :actors_involved
      remove :authorities_alerted
      remove :disembarked_by
      remove :outcome_actors
      remove :alerted_by
      remove :boat_engine_status
    end
  end
end
