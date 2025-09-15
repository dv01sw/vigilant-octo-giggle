defmodule CaseManager.Repo.Migrations.AddActorsInvolvedGeneratedTrigger do
  use Ecto.Migration

  def up do
    execute """
    ALTER TABLE cases ADD COLUMN IF NOT EXISTS actors_involved_generated TEXT;
    """

    execute """
    CREATE OR REPLACE FUNCTION update_actors_involved_generated()
    RETURNS TRIGGER AS $$
    BEGIN
      WITH actor_names AS (
        SELECT name FROM actors
        WHERE id IN (
          SELECT actor_id FROM cases_actors_alerted WHERE case_id = COALESCE(NEW.case_id, OLD.case_id)
          UNION
          SELECT actor_id FROM cases_actors_outcome WHERE case_id = COALESCE(NEW.case_id, OLD.case_id)
          UNION
          SELECT actor_id FROM cases_actors_other WHERE case_id = COALESCE(NEW.case_id, OLD.case_id)
          UNION
          SELECT actor_id FROM cases_actors_authorities WHERE case_id = COALESCE(NEW.case_id, OLD.case_id)
          UNION
          SELECT actor_id FROM cases_actors_disembarked WHERE case_id = COALESCE(NEW.case_id, OLD.case_id)
          UNION
          SELECT actor_id FROM cases_actors_assisted WHERE case_id = COALESCE(NEW.case_id, OLD.case_id)
        )
      )
      UPDATE cases
      SET actors_involved_generated = (
        SELECT string_agg(name, ', ' ORDER BY name)
        FROM actor_names
      )
      WHERE id = COALESCE(NEW.case_id, OLD.case_id);

      RETURN COALESCE(NEW, OLD);
    END;
    $$ LANGUAGE plpgsql;
    """

    # Create triggers for all actor junction tables
    for table <- [
          "cases_actors_alerted",
          "cases_actors_outcome",
          "cases_actors_other",
          "cases_actors_authorities",
          "cases_actors_disembarked",
          "cases_actors_assisted"
        ] do
      execute """
      CREATE  OR REPLACE TRIGGER #{table}_update_actors
      AFTER INSERT OR UPDATE OR DELETE ON #{table}
      FOR EACH ROW
      EXECUTE FUNCTION update_actors_involved_generated();
      """
    end
  end

  def down do
    # Drop triggers
    for table <- [
          "cases_actors_alerted",
          "cases_actors_outcome",
          "cases_actors_other",
          "cases_actors_authorities",
          "cases_actors_disembarked"
        ] do
      execute "DROP TRIGGER IF EXISTS #{table}_update_actors ON #{table};"
    end

    execute "DROP FUNCTION IF EXISTS update_actors_involved_generated;"
    execute "ALTER TABLE cases DROP COLUMN IF EXISTS actors_involved_generated;"
  end
end
