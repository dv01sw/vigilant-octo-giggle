defmodule CaseManager.Repo.Migrations.AddInterceptionEgToOutcomeConstraint do
  use Ecto.Migration

  def change do
    drop_if_exists constraint("cases", :outcome_constraint)

    create constraint("cases", :outcome_constraint,
             check:
               "outcome IN ('unknown', 'interception_libya', 'interception_tn', 'interception_eg', 'ngo_rescue', 'afm_rescue', 'hcg_rescue', 'italy_rescue', 'merv_interception', 'merv_rescue', 'returned', 'arrived', 'autonomous', 'empty_boat', 'shipwreck')"
           )
  end
end
