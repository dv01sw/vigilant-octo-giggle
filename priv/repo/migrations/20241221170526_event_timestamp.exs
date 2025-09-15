defmodule CaseManager.Repo.Migrations.EventTimestamp do
  use Ecto.Migration

  def change do
    alter table(:events) do
      add :timestamp, :utc_datetime
    end
  end
end
