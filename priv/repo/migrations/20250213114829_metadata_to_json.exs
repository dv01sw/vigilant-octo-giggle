defmodule CaseManager.Repo.Migrations.MetadataToJson do
  use Ecto.Migration

  def change do
    alter table(:events) do
      remove :metadata
      add :metadata, :map
    end
  end
end
