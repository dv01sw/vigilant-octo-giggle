defmodule CaseManager.Repo.Migrations.UnknownSarZone do
  use Ecto.Migration

  def change do
    execute "UPDATE cases SET sar_zone = NULL WHERE sar_zone = 'unknown'",
            "UPDATE cases SET sar_zone = 'unknown' WHERE sar_zone IS NULL"
  end
end
