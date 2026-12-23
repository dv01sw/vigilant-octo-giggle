defmodule CaseManager.Repo.Migrations.RetireDocumentationLightRole do
  use Ecto.Migration

  def up do
    execute("""
    UPDATE private.users
    SET role = 'map_only'
    WHERE role IN ('documentation_light', 'eb_3sc_documentation')
    """)
  end
end
