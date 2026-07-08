defmodule CaseManager.Repo.Migrations.AddActorsInvolvedGeneratedGinIndex do
  use Ecto.Migration

  def change do
    execute(
      """
      CREATE INDEX cases_actors_involved_generated_names_gin_index
      ON cases USING gin (string_to_array(COALESCE(actors_involved_generated, ''), ', '))
      """,
      "DROP INDEX IF EXISTS cases_actors_involved_generated_names_gin_index"
    )
  end
end
