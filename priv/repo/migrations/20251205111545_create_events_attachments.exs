defmodule CaseManager.Repo.Migrations.CreateEventsAttachments do
  use Ecto.Migration

  def change do
    create table(:events_attachments, primary_key: false) do
      add :event_id, references(:events, on_delete: :delete_all), null: false
      add :attachment_id, references(:attachment, on_delete: :delete_all), null: false
    end

    create unique_index(:events_attachments, [:event_id, :attachment_id])
    create index(:events_attachments, [:attachment_id])
  end
end
