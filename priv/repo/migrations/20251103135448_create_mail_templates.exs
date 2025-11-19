defmodule CaseManager.Repo.Migrations.CreateMailTemplates do
  use Ecto.Migration

  def change do
    create table(:mail_templates) do
      add :name, :string
      add :subject, :string
      add :body, :text
      add :priority, :integer
      add :active, :boolean

      timestamps(type: :utc_datetime)
    end
  end
end
