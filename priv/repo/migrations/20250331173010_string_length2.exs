defmodule CaseManager.Repo.Migrations.StringLength2 do
  use Ecto.Migration

  def change do
    alter table(:cases) do
      modify :urls, :text, from: :string
      modify :phone_number, :text, from: :string
    end
  end
end
