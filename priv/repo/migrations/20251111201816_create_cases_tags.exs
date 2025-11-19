defmodule CaseManager.Repo.Migrations.CreateCasesTags do
  use Ecto.Migration

  def change do
    create table(:cases_tags) do
      add :case_id, :string
      add :tag_id, :int

      timestamps(type: :utc_datetime)
    end
  end
end
