defmodule CaseManager.Repo.Migrations.AddInternalUrlAndChatDateToCases do
  use Ecto.Migration

  def change do
    alter table(:cases) do
      add :internal_url, :string
      add :chat_date, :timestamptz
    end

    # Disable the check constraints
    execute "ALTER TABLE cases DROP CONSTRAINT IF EXISTS cases_name_parts_check;"
    execute "ALTER TABLE cases DROP CONSTRAINT IF EXISTS cases_name_format_check;"

    execute """
    ALTER TABLE cases
    ADD CONSTRAINT cases_name_parts_check
    CHECK (check_case_name_parts(name, id));
    """
  end
end
