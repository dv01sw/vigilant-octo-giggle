defmodule CaseManager.Repo.Migrations.EnumCleanUps do
  use Ecto.Migration

  def up do
    # Remove leftover lat/lon columns from places
    execute """
    DO $$
    BEGIN
    IF EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = 'public'
        AND table_name = 'places'
        AND column_name = 'lat'
    ) THEN
        EXECUTE 'ALTER TABLE places DROP COLUMN lat';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = 'public'
        AND table_name = 'places'
        AND column_name = 'lon'
    ) THEN
        EXECUTE 'ALTER TABLE places DROP COLUMN lon';
    END IF;
    END $$;
    """

    drop_if_exists constraint("cases", :boat_type_constraint)

    # Change fishing_vessel boat_type to fishing
    execute """
    UPDATE cases
    SET boat_type = 'fishing'
    WHERE boat_type = 'fishing_vessel';
    """

    create constraint("cases", :boat_type_constraint,
             check:
               "boat_type IN ('unknown', 'rubber', 'wood', 'iron', 'fiberglass', 'fishing', 'other', 'sailing')"
           )

    drop_if_exists constraint("cases", :outcome_constraint)

    # Make outcomes consistent
    execute """
    UPDATE cases
    SET outcome = 'interception_ly'
    WHERE outcome = 'interception_libya';
    """

    execute """
    UPDATE cases
    SET outcome = 'rescue_ngo'
    WHERE outcome = 'ngo_rescue';
    """

    execute """
    UPDATE cases
    SET outcome = 'rescue_mt'
    WHERE outcome = 'afm_rescue';
    """

    execute """
    UPDATE cases
    SET outcome = 'rescue_gr'
    WHERE outcome = 'hcg_rescue';
    """

    execute """
    UPDATE cases
    SET outcome = 'rescue_it'
    WHERE outcome = 'italy_rescue';
    """

    execute """
    UPDATE cases
    SET outcome = 'rescue_frontex'
    WHERE outcome = 'frontex_rescue';
    """

    execute """
    UPDATE cases
    SET outcome = 'interception_merv'
    WHERE outcome = 'merv_interception';
    """

    execute """
    UPDATE cases
    SET outcome = 'rescue_merv'
    WHERE outcome = 'merv_rescue';
    """

    create constraint("cases", :outcome_constraint,
             check:
               "outcome IN ('unknown', 'arrived', 'autonomous', 'rescue', 'rescue_ngo', 'rescue_mt', 'rescue_gr', 'rescue_it', 'rescue_merv', 'rescue_frontex', 'interception', 'interception_ly', 'interception_tn', 'interception_eg', 'interception_merv', 'returned', 'shipwreck', 'empty_boat')"
           )
  end
end
