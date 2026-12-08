defmodule CaseManager.Repo.Migrations.CreateReportingCutoffs do
  use Ecto.Migration

  def up do
    create table(:reporting_cutoffs, primary_key: false) do
      add :report, :string, primary_key: true
      add :complete_through, :date, null: false

      add :updated_by_id,
          references(:users, prefix: "private", type: :id, on_delete: :nilify_all)

      timestamps(type: :utc_datetime)
    end

    create constraint(
             :reporting_cutoffs,
             :reporting_cutoffs_complete_through_month_start,
             check: "complete_through = date_trunc('month', complete_through)::date"
           )

    execute("""
    DO $$
    BEGIN
      IF to_regclass('public.reviewed_months') IS NOT NULL THEN
        INSERT INTO reporting_cutoffs
          (report, complete_through, inserted_at, updated_at)
        SELECT
          'monthly_statistics',
          MAX(make_date(year, month, 1)),
          NOW()::timestamp(0),
          NOW()::timestamp(0)
        FROM reviewed_months
        HAVING COUNT(*) > 0
        ON CONFLICT (report) DO NOTHING;
      END IF;
    END
    $$;
    """)
  end

  def down do
    drop table(:reporting_cutoffs)
  end
end
