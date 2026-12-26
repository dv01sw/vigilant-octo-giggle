defmodule CaseManager.ReportingCutoffsTest do
  use CaseManager.DataCase, async: true

  import CaseManager.AccountsFixtures

  alias CaseManager.ReportingCutoffs

  describe "reporting cutoffs" do
    test "returns nil when completeness has not been confirmed" do
      assert ReportingCutoffs.get(:monthly_statistics) == nil
    end

    test "accepts a known report name as a string and rejects unknown names" do
      assert {:ok, _} =
               ReportingCutoffs.set(user_scope_fixture(), "monthly_statistics", ~D[2026-04-01])

      assert ReportingCutoffs.get("monthly_statistics") == ~D[2026-04-01]
      assert_raise ArgumentError, fn -> ReportingCutoffs.get("unknown-report") end
    end

    test "advances a cutoff and records the latest month" do
      scope = user_scope_fixture()

      assert {:ok, _cutoff} =
               ReportingCutoffs.advance(scope, :monthly_statistics, ~D[2026-04-01])

      assert ReportingCutoffs.get(:monthly_statistics) == ~D[2026-04-01]

      assert {:ok, _cutoff} =
               ReportingCutoffs.advance(scope, :monthly_statistics, ~D[2026-02-01])

      assert ReportingCutoffs.get(:monthly_statistics) == ~D[2026-04-01]
    end

    test "sets an exact cutoff for administrative corrections" do
      scope = user_scope_fixture()

      assert {:ok, _cutoff} =
               ReportingCutoffs.set(scope, :monthly_statistics, ~D[2026-04-01])

      assert {:ok, _cutoff} =
               ReportingCutoffs.set(scope, :monthly_statistics, ~D[2026-03-01])

      assert ReportingCutoffs.get(:monthly_statistics) == ~D[2026-03-01]
    end

    test "rejects a cutoff that is not the first day of a month" do
      assert {:error, changeset} =
               ReportingCutoffs.advance(
                 user_scope_fixture(),
                 :monthly_statistics,
                 ~D[2026-04-02]
               )

      assert "must be the first day of a month" in errors_on(changeset).complete_through
    end
  end
end
