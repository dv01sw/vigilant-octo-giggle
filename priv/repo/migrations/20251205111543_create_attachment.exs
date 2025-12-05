defmodule CaseManager.Repo.Migrations.CreateAttachment do
  use Ecto.Migration

  def change do
    create table(:attachment) do
      add :path, :string
      add :original_filename, :string
      add :storage, :string, default: "local", null: false
      add :content_type, :string
      add :width, :integer
      add :height, :integer
      add :variants, :map, default: %{}, null: false

      timestamps(type: :utc_datetime)
    end
  end
end
