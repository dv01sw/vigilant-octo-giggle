defmodule CaseManager.Repo.Migrations.AddInvolvedActorToCasePositions do
  use Ecto.Migration

  def change do
    alter table(:case_positions) do
      add :involved_actor_id, references(:actors, on_delete: :nilify_all)
    end

    create index(:case_positions, [:involved_actor_id])
  end
end
