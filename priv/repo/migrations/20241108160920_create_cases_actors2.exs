defmodule CaseManager.Repo.Migrations.CreateCasesActors2 do
  use Ecto.Migration

  def change do
    tables = [
      :cases_actors_authorities,
      :cases_actors_disembarked
    ]

    tables
    |> Enum.each(&create_relationship_table/1)
  end

  defp create_relationship_table(table_name) do
    create table(table_name, primary_key: false) do
      add :case_id, references(:cases, on_delete: :delete_all, type: :string), null: false
      add :actor_id, references(:actors, on_delete: :delete_all), null: false
    end

    create unique_index(table_name, [:case_id, :actor_id])
  end
end
