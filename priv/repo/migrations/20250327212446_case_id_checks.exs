defmodule CaseManager.Repo.Migrations.CaseIdChecks do
  use Ecto.Migration

  def up do
    # Create a function that checks if any part of a case name appears in other cases
    execute """
    CREATE OR REPLACE FUNCTION check_case_name_parts(p_name text, p_id text)
    RETURNS boolean AS $$
    DECLARE
      part text;
    BEGIN
      -- Exact matches are handled by the unique index
      IF p_name NOT LIKE '%/%' THEN
        IF EXISTS (
          SELECT 1
          FROM cases c
          WHERE c.id != p_id
          AND c.name LIKE '%' || p_name || '%'
          AND c.name != p_name
        ) THEN
          RETURN false;
        END IF;
        RETURN true;
      END IF;

      -- Split the case name by '/' and check each part
      FOREACH part IN ARRAY string_to_array(p_name, '/')
      LOOP
        -- Trim the part
        part := trim(part);

        -- Check if this part appears in any other case name
        IF EXISTS (
          SELECT 1
          FROM cases c
          WHERE c.id != p_id
          AND c.name LIKE '%' || part || '%'
        ) THEN
          RETURN false;
        END IF;
      END LOOP;

      RETURN true;
    END;
    $$ LANGUAGE plpgsql;
    """

    # Create the check constraint
    execute "ALTER TABLE cases DROP CONSTRAINT IF EXISTS cases_name_parts_check;"

    execute """
    ALTER TABLE cases
    ADD CONSTRAINT cases_name_parts_check
    CHECK (check_case_name_parts(name, id));
    """
  end

  def down do
    execute "ALTER TABLE cases DROP CONSTRAINT IF EXISTS cases_name_parts_check;"
    execute "DROP FUNCTION IF EXISTS check_case_name_parts(text, text);"
  end
end
