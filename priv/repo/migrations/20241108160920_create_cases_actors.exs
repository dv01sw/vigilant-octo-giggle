defmodule CaseManager.Repo.Migrations.CreateCasesActors do
  use Ecto.Migration

  def change do
    tables = [
      :cases_actors_alerted,
      :cases_actors_outcome,
      :cases_actors_other,
      :cases_actors_authorities,
      :cases_actors_disembarked
    ]

    tables
    |> Enum.each(&create_relationship_table/1)
  end

  defp create_relationship_table(table_name) do
    create table(table_name, primary_key: false) do
      add :case_id, references(:cases, on_delete: :delete_all, type: :string),
        null: false,
        primary_key: true

      add :actor_id, references(:actors, on_delete: :delete_all), null: false, primary_key: true
    end
  end
end
