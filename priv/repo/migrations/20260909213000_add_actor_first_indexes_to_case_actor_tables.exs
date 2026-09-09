defmodule CaseManager.Repo.Migrations.AddActorFirstIndexesToCaseActorTables do
  use Ecto.Migration

  def change do
    for table <- [
          :cases_actors_alerted,
          :cases_actors_outcome,
          :cases_actors_other,
          :cases_actors_authorities,
          :cases_actors_disembarked,
          :cases_actors_assisted
        ] do
      create index(table, [:actor_id, :case_id])
    end
  end
end
