defmodule CaseManager.Repo.Migrations.DropStatusConstraints do
  use Ecto.Migration

  def change do
    # Status constraint
    drop_if_exists constraint("cases", :status_constraint)
  end
end
