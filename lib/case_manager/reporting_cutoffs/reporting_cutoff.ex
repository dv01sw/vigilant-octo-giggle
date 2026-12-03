defmodule CaseManager.ReportingCutoffs.ReportingCutoff do
  use Ecto.Schema

  import Ecto.Changeset

  alias CaseManager.Accounts.User

  @primary_key {:report, :string, autogenerate: false}
  schema "reporting_cutoffs" do
    field :complete_through, :date
    belongs_to :updated_by, User

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(reporting_cutoff, attrs) do
    reporting_cutoff
    |> cast(attrs, [:complete_through])
    |> validate_required([:report, :complete_through])
    |> validate_change(:complete_through, fn :complete_through, date ->
      if date == Date.beginning_of_month(date) do
        []
      else
        [complete_through: "must be the first day of a month"]
      end
    end)
    |> check_constraint(:complete_through,
      name: :reporting_cutoffs_complete_through_month_start
    )
  end
end
