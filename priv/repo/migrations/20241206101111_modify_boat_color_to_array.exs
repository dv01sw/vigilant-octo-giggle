defmodule CaseManager.Repo.Migrations.ModifyBoatColorToArray do
  use Ecto.Migration

  def change do
    # Remove the existing check constraint
    execute "ALTER TABLE cases DROP CONSTRAINT IF EXISTS cases_boat_color_check"

    # Create the new column
    alter table(:cases) do
      add :boat_colors, {:array, :string}
    end

    # Copy data from old column to new column
    execute """
    UPDATE cases
    SET boat_colors = ARRAY[boat_color::text]
    WHERE boat_color IS NOT NULL
    """

    # Remove the old column
    alter table(:cases) do
      remove :boat_color
    end

    execute """
    ALTER TABLE cases
    ADD CONSTRAINT cases_boat_colors_check
    CHECK (boat_colors <@ ARRAY['unknown', 'black', 'blue', 'brown', 'gray', 'green', 'other', 'red', 'white', 'yellow']::varchar[])
    """
  end
end
