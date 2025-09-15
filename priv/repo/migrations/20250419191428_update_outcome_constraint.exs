defmodule CaseManager.Repo.Migrations.UpdateOutcomeConstraint do
  use Ecto.Migration

  def change do
    execute "ALTER TABLE cases DROP CONSTRAINT outcome_constraint"

    create constraint("cases", :outcome_constraint,
             check:
               "outcome IN ('unknown', 'interception', 'interception_libya', 'interception_tn', 'interception_eg', 'ngo_rescue', 'rescue', 'afm_rescue', 'hcg_rescue', 'italy_rescue', 'merv_interception', 'merv_rescue', 'returned', 'arrived', 'autonomous', 'empty_boat', 'shipwreck', 'frontex_rescue')"
           )
  end
end
