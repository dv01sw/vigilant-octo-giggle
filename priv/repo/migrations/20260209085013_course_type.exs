defmodule CaseManager.Repo.Migrations.CourseType do
  use Ecto.Migration

  def change do
    alter table(:case_positions) do
      add :course_type, :string
    end
  end
end
