defmodule CaseManager.Repo.Migrations.ActorEmails do
  use Ecto.Migration

  def change do
    alter table(:actors) do
      add :emails, :text
    end
  end
end
