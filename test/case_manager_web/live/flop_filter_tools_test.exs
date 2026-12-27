defmodule CaseManagerWeb.FlopFilterToolsTest do
  use CaseManager.DataCase, async: true

  import CaseManager.CasesFixtures

  alias CaseManager.Cases.Case
  alias CaseManagerWeb.FlopFilterTools

  test "validates case filters against the resource and keeps the original query for invalid filters" do
    active = case_fixture(%{status: :open})
    inactive = case_fixture(%{status: :closed})
    query = from(c in Case, order_by: c.name)

    params = %{"filters" => [%{"field" => "status", "op" => "==", "value" => "open"}]}
    filtered = FlopFilterTools.apply_flop_filters(query, %{params: params, resource_module: Case})
    assert [%{id: active_id}] = Repo.all(filtered)
    assert active_id == active.id

    invalid = %{"filters" => [%{"field" => "not_a_case_field", "op" => "==", "value" => "open"}]}
    result = FlopFilterTools.apply_flop_filters(query, %{params: invalid, resource_module: Case})
    assert MapSet.new(Repo.all(result), & &1.id) == MapSet.new([active.id, inactive.id])
  end

  test "can apply ordinary query filters without a declared resource" do
    active = case_fixture(%{status: :open})
    case_fixture(%{status: :closed})
    query = from(c in Case)

    params = %{"filters" => [%{"field" => "status", "op" => "==", "value" => "open"}]}
    assert [%{id: id}] = query |> FlopFilterTools.apply_flop_filters(params) |> Repo.all()
    assert id == active.id
    assert FlopFilterTools.flop_opts(nil) == []
  end
end
