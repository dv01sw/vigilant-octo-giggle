defmodule CaseManager.Repo.Migrations.AddConstraintsToCasesTags do
  use Ecto.Migration

  def up do
    # 1. Clean up duplicates before adding unique index
    execute """
    DELETE FROM cases_tags a USING (
      SELECT MIN(id) as id, case_id, tag_id
      FROM cases_tags
      GROUP BY case_id, tag_id
      HAVING COUNT(*) > 1
    ) b
    WHERE a.case_id = b.case_id
    AND a.tag_id = b.tag_id
    AND a.id <> b.id
    """

    # 2. Clean up orphaned records
    execute "DELETE FROM cases_tags WHERE tag_id NOT IN (SELECT id FROM tags)"
    execute "DELETE FROM cases_tags WHERE case_id NOT IN (SELECT id FROM cases)"

    # 3. Add unique index
    create unique_index(:cases_tags, [:case_id, :tag_id])

    # 4. Add foreign key constraints with cascade delete
    # Note: case_id is a string, tag_id is an integer.
    alter table(:cases_tags) do
      modify :case_id, references(:cases, on_delete: :delete_all, type: :string, column: :id),
        from: :string

      modify :tag_id, references(:tags, on_delete: :delete_all, type: :integer, column: :id),
        from: :integer
    end
  end

  def down do
    drop unique_index(:cases_tags, [:case_id, :tag_id])

    alter table(:cases_tags) do
      modify :case_id, :string,
        from: references(:cases, on_delete: :delete_all, type: :string, column: :id)

      modify :tag_id, :integer,
        from: references(:tags, on_delete: :delete_all, type: :integer, column: :id)
    end
  end
end
