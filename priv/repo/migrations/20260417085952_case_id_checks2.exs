defmodule CaseManager.Repo.Migrations.CaseIdChecks2 do
  use Ecto.Migration

  def up do
    # Create a function that checks if any part of a case name appears in other cases
    execute """
    CREATE OR REPLACE FUNCTION public.check_case_name_parts(p_name text, p_id text)
     RETURNS boolean
     LANGUAGE plpgsql
    AS $function$
    DECLARE
      part text;
    BEGIN
      -- Split the new name by '/' and check each part
      FOR part IN SELECT unnest(string_to_array(p_name, '/')) LOOP
        part := trim(part);

        IF part IS NULL OR part = '' THEN
          CONTINUE;
        END IF;

        -- Check if this exact part exists in any other case name as a whole identifier.
        -- We split the existing 'c.name' by '/' and check for exact equality ('=').
        IF EXISTS (
          SELECT 1
          FROM cases c, LATERAL unnest(string_to_array(c.name, '/')) AS existing_part
          WHERE c.id != p_id
            AND trim(existing_part) = part
        ) THEN
          RETURN false; -- Duplicate identifier found
        END IF;
      END LOOP;

      RETURN true;
    END;
    $function$;
    """
  end

  def down do
  end
end
