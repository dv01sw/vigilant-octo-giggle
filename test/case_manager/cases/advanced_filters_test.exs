defmodule CaseManager.Cases.AdvancedFiltersTest do
  use CaseManager.DataCase, async: true

  import CaseManager.CasesFixtures
  import CaseManager.ActorsFixtures

  alias CaseManager.Cases.AdvancedFilters
  alias CaseManager.Cases.Case

  test "date equality includes the whole calendar day" do
    first = case_fixture(%{occurred_at: ~U[2025-01-02 00:00:00Z]})
    last = case_fixture(%{occurred_at: ~U[2025-01-02 23:59:59Z]})
    case_fixture(%{occurred_at: ~U[2025-01-03 00:00:00Z]})

    query =
      AdvancedFilters.date_filter(Case, %Flop.Filter{value: ~D[2025-01-02], op: :>=},
        source: :occurred_at
      )

    query =
      AdvancedFilters.date_filter(query, %Flop.Filter{value: ~D[2025-01-02], op: :<=},
        source: :occurred_at
      )

    assert case_ids(query) == MapSet.new([first.id, last.id])
  end

  test "month equality respects the year and month boundaries" do
    first = case_fixture(%{occurred_at: ~U[2025-02-01 00:00:00Z]})
    last = case_fixture(%{occurred_at: ~U[2025-02-28 23:59:59Z]})
    case_fixture(%{occurred_at: ~U[2024-02-15 12:00:00Z]})
    case_fixture(%{occurred_at: ~U[2025-03-01 00:00:00Z]})

    query =
      AdvancedFilters.month_filter(Case, %Flop.Filter{value: "2025-02", op: :>=},
        source: :occurred_at
      )

    query =
      AdvancedFilters.month_filter(query, %Flop.Filter{value: "2025-02", op: :<=},
        source: :occurred_at
      )

    assert case_ids(query) == MapSet.new([first.id, last.id])
  end

  test "can look up cases with unknown departure country or SAR zone" do
    case_record = case_fixture()
    filter = %Flop.Filter{value: "unknown", op: :==}
    query = from(c in Case, left_join: p in assoc(c, :departure_place), as: :place)

    assert case_ids(AdvancedFilters.departure_country_filter(query, filter, [])) ==
             MapSet.new([case_record.id])

    assert case_ids(AdvancedFilters.sar_zone_filter(query, filter, [])) ==
             MapSet.new([case_record.id])
  end

  test "matches a known departure country case-insensitively" do
    matching = case_fixture(%{departure_country: "Tunisia"})
    case_fixture(%{departure_country: "Italy"})
    case_fixture()
    query = from(c in Case, left_join: p in assoc(c, :departure_place), as: :place)

    filtered =
      AdvancedFilters.departure_country_filter(query, %Flop.Filter{value: "TUNISIA", op: :==}, [])

    assert case_ids(filtered) == MapSet.new([matching.id])
  end

  test "matches a known SAR zone and excludes cases in other zones" do
    matching = case_fixture(%{sar_zone: :sar1})
    case_fixture(%{sar_zone: :sar2})
    case_fixture()
    query = from(c in Case, left_join: p in assoc(c, :departure_place), as: :place)

    filter = %Flop.Filter{value: "sar1", op: :==}

    assert case_ids(AdvancedFilters.sar_zone_filter(query, filter, [])) ==
             MapSet.new([matching.id])
  end

  test "matches complete names from generated case involvement" do
    chosen = actor_fixture(%{name: "Rescue"})
    similar = actor_fixture(%{name: "Rescue Support"})
    included = case_fixture()
    excluded = case_fixture()

    Repo.insert_all("cases_actors_other", [
      %{case_id: included.id, actor_id: chosen.id},
      %{case_id: excluded.id, actor_id: similar.id}
    ])

    filter = %Flop.Filter{value: chosen.name, op: :in}

    assert case_ids(AdvancedFilters.actors_involved_generated_names_filter(Case, filter, [])) ==
             MapSet.new([included.id])
  end

  test "matches exact outcome actor names and leaves the query alone for an empty selection" do
    chosen = actor_fixture(%{name: "Rescue"})
    similar = actor_fixture(%{name: "Rescue Support"})
    included = case_fixture()
    excluded = case_fixture()

    Repo.insert_all("cases_actors_outcome", [
      %{case_id: included.id, actor_id: chosen.id},
      %{case_id: excluded.id, actor_id: similar.id}
    ])

    filter = %Flop.Filter{value: [chosen.name], op: :in}

    assert case_ids(AdvancedFilters.actors_outcome_names_filter(Case, filter, [])) ==
             MapSet.new([included.id])

    empty = %Flop.Filter{value: [], op: :in}
    assert AdvancedFilters.actors_outcome_names_filter(Case, empty, []) == Case
    assert AdvancedFilters.actors_involved_generated_names_filter(Case, empty, []) == Case
  end

  defp case_ids(query), do: query |> Repo.all() |> MapSet.new(& &1.id)
end
