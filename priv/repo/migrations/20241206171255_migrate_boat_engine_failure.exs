defmodule CaseManager.Repo.Migrations.MigrateBoatEngineFailure do
  use Ecto.Migration

  def change do
    alter table(:cases) do
      add :boat_number_of_engines_running, :integer
    end

    # Migrate data
    execute """
    UPDATE cases
    SET boat_number_of_engines_running = CASE
      WHEN boat_engine_failure = 'yes' THEN 0
      WHEN boat_engine_failure = 'no' AND boat_number_of_engines IS NOT NULL THEN boat_number_of_engines
      WHEN boat_engine_failure = 'no' AND boat_number_of_engines IS NULL THEN 1
      ELSE NULL
    END
    """

    execute """
    UPDATE cases
    SET boat_number_of_engines = boat_number_of_engines_running
    WHERE boat_number_of_engines IS NULL
    AND boat_number_of_engines_running IS NOT NULL
    """

    # Drop boat engine failure constraint
    drop_if_exists constraint("cases", :boat_engine_failure_constraint)

    # Remove old column
    alter table(:cases) do
      remove :boat_engine_failure
    end
  end
end
