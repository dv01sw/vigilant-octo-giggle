defmodule CaseManager.Tags.CasesTags do
  use Ecto.Schema

  schema "cases_tags" do
    belongs_to :case, CaseManager.Cases.Case, type: :string
    belongs_to :tag, CaseManager.Tags.Tag
    timestamps()
  end
end
