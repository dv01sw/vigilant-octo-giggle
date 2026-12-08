defmodule CaseManager.ReportingCutoffs do
  @moduledoc """
  Stores application-wide cutoffs through which reporting data is considered complete.

  Cutoffs are core data so reports can communicate data completeness without depending
  on the workflow plugin that may advance them.
  """

  import Ecto.Query, warn: false

  alias CaseManager.Accounts.Scope
  alias CaseManager.Repo
  alias CaseManager.ReportingCutoffs.ReportingCutoff

  @reports %{monthly_statistics: "monthly_statistics"}

  @doc "Returns the completion month for a report, or `nil` when it is unconfirmed."
  def get(report) do
    case Repo.get(ReportingCutoff, report_name!(report)) do
      nil -> nil
      %ReportingCutoff{complete_through: complete_through} -> complete_through
    end
  end

  @doc """
  Sets a report's cutoff to an exact month.

  This is intended for administrative configuration and corrections. The date
  must be the first day of a calendar month.
  """
  def set(%Scope{user: user}, report, %Date{} = complete_through) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    user
    |> new_changeset(report, complete_through)
    |> Repo.insert(
      conflict_target: [:report],
      on_conflict: [
        set: [
          complete_through: complete_through,
          updated_by_id: user.id,
          updated_at: now
        ]
      ],
      returning: true
    )
  end

  @doc """
  Advances a report's cutoff without allowing an older month to move it backwards.

  The date must be the first day of a calendar month.
  """
  def advance(%Scope{user: user}, report, %Date{} = complete_through) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    conflict_query =
      from cutoff in ReportingCutoff,
        update: [
          set: [
            complete_through:
              fragment("GREATEST(?, EXCLUDED.complete_through)", cutoff.complete_through),
            updated_by_id: ^user.id,
            updated_at: ^now
          ]
        ]

    user
    |> new_changeset(report, complete_through)
    |> Repo.insert(
      conflict_target: [:report],
      on_conflict: conflict_query,
      returning: true
    )
  end

  defp new_changeset(user, report, complete_through) do
    %ReportingCutoff{report: report_name!(report), updated_by_id: user.id}
    |> ReportingCutoff.changeset(%{complete_through: complete_through})
  end

  defp report_name!(report) when is_atom(report) do
    Map.fetch!(@reports, report)
  end

  defp report_name!(report) when is_binary(report) do
    if report in Map.values(@reports) do
      report
    else
      raise ArgumentError, "unknown report: #{inspect(report)}"
    end
  end
end
