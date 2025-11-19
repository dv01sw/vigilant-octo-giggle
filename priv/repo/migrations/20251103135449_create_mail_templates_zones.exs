defmodule CaseManager.Repo.Migrations.CreateMailTemplatesZones do
  use Ecto.Migration

  def change do
    create table(:active_zones_mail_templates) do
      add :mail_template_id, :string
      add :zone_id, :string

      timestamps(type: :utc_datetime)
    end
  end
end
