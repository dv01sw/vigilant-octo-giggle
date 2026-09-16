defmodule CaseManager.CasesTest do
  use CaseManager.DataCase, async: true

  alias CaseManager.Cases
  alias CaseManager.Accounts.Scope
  alias CaseManager.Positions
  alias CaseManager.CaseNationalities
  alias CaseManager.Cases.Case
  alias CaseManager.DeletedCases.DeletedCase
  import CaseManager.CasesFixtures
  import CaseManager.AccountsFixtures
  import CaseManager.PositionsFixtures
  import CaseManager.CaseNationalitiesFixtures

  describe "cases" do
    @invalid_attrs %{
      archived_at: nil,
      closed_at: nil,
      created_at: nil,
      deleted_at: nil,
      description: nil,
      identifier: nil,
      is_archived: nil,
      opened_at: nil,
      status: nil,
      status_note: nil,
      title: nil,
      updated_at: nil
    }

    @valid_attrs %{
      name: "DC0011-2023",
      notes: "some notes",
      status: :open,
      occurred_at: ~U[2024-03-08 08:58:00Z],
      departure_country: "some departure_country",
      departed_at: ~U[2024-03-08 08:58:00Z],
      sar_zone: :sar1,
      phone_number: "some phone_number",
      authorities_details: "some authorities_details",
      boat_type: :rubber,
      boat_notes: "some boat_notes",
      boat_color: :red,
      boat_number_of_engines: 42,
      pob_total: 42,
      pob_men: 42,
      pob_women: 42,
      pob_minors: 42,
      pob_gender_ambiguous: 42,
      pob_medical_cases: 42,
      people_dead: 42,
      people_missing: 42,
      outcome: :interception_ly,
      arrived_at: ~U[2024-03-08 08:58:00Z],
      place_of_arrival: "Salerno",
      followup_needed: true,
      urls: "some urls"
    }

    test "list_cases/0 returns all cases" do
      case = case_fixture()
      assert Cases.list_cases() == [case]
    end

    test "get_case!/1 returns the case with given id" do
      case = case_fixture()
      assert Cases.get_case!(case.id, false) == case
    end

    test "create_case/1 with valid data creates a case" do
      assert {:ok, %Case{} = case} = Cases.create_case(@valid_attrs)
      assert case.name == "DC0011-2023"
      assert case.notes == "some notes"
      assert case.status == :open
      assert case.occurred_at == ~U[2024-03-08 08:58:00Z]
      assert case.departure_country == "some departure_country"
      assert case.departed_at == ~U[2024-03-08 08:58:00Z]
      assert case.sar_zone == :sar1
      assert case.phone_number == "some phone_number"
      assert case.authorities_details == "some authorities_details"
      assert case.boat_type == :rubber
      assert case.boat_notes == "some boat_notes"
      assert case.boat_number_of_engines == 42
      assert case.pob_total == 42
      assert case.pob_men == 42
      assert case.pob_women == 42
      assert case.pob_minors == 42
      assert case.pob_gender_ambiguous == 42
      assert case.pob_medical_cases == 42
      assert case.people_dead == 42
      assert case.people_missing == 42
      assert case.outcome == :interception_ly
      assert case.arrived_at == ~U[2024-03-08 08:58:00Z]
      assert case.place_of_arrival == "Salerno"
      assert case.followup_needed == true
      assert case.urls == "some urls"
    end

    test "create_case/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Cases.create_case(@invalid_attrs)
    end

    test "create_case/1 with no data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Cases.create_case()
    end

    test "update_case/2 with valid data updates the case" do
      case = case_fixture()

      update_attrs = %{
        name: "DC0011-2022",
        notes: "some updated notes",
        status: :closed,
        occurred_at: ~U[2024-03-08 08:58:00Z],
        departure_country: "Libya",
        departed_at: ~U[2024-03-08 08:58:00Z],
        sar_zone: :sar1,
        phone_number: "some updated phone_number",
        authorities_details: "some updated authorities_details",
        boat_type: :rubber,
        boat_notes: "some updated boat_notes",
        boat_colors: [:red],
        boat_number_of_engines: 42,
        pob_total: 42,
        pob_men: 42,
        pob_women: 42,
        pob_minors: 42,
        pob_gender_ambiguous: 42,
        pob_medical_cases: 42,
        people_dead: 42,
        people_missing: 42,
        outcome: :interception_ly,
        arrived_at: ~U[2024-03-08 08:58:00Z],
        place_of_arrival: "Salento",
        followup_needed: true,
        urls: "some updated urls"
      }

      assert {:ok, %Case{} = case} = Cases.update_case(case, update_attrs)

      assert case.name == "DC0011-2022"
      assert case.notes == "some updated notes"
      assert case.status == :closed
      assert case.occurred_at == ~U[2024-03-08 08:58:00Z]
      assert case.departure_country == "Libya"
      assert case.departed_at == ~U[2024-03-08 08:58:00Z]
      assert case.sar_zone == :sar1
      assert case.phone_number == "some updated phone_number"
      assert case.authorities_details == "some updated authorities_details"
      assert case.boat_type == :rubber
      assert case.boat_notes == "some updated boat_notes"
      assert case.boat_colors == [:red]
      assert case.boat_number_of_engines == 42
      assert case.pob_total == 42
      assert case.pob_men == 42
      assert case.pob_women == 42
      assert case.pob_minors == 42
      assert case.pob_gender_ambiguous == 42
      assert case.pob_medical_cases == 42
      assert case.people_dead == 42
      assert case.people_missing == 42
      assert case.outcome == :interception_ly
      assert case.arrived_at == ~U[2024-03-08 08:58:00Z]
      assert case.place_of_arrival == "Salento"
      assert case.followup_needed == true
      assert case.urls == "some updated urls"
    end

    test "update_case/2 with invalid data returns error changeset" do
      case = case_fixture()
      assert {:error, %Ecto.Changeset{}} = Cases.update_case(case, @invalid_attrs)
      assert case == Cases.get_case!(case.id, false)
    end

    test "delete_case/1 deletes the case" do
      case = case_fixture()
      assert {:ok, %Case{}} = Cases.delete_case(case)
      assert_raise Ecto.NoResultsError, fn -> Cases.get_case!(case.id) end
    end

    test "delete_case/1 creates an entry in deleted_cases" do
      case = case_fixture()
      {:ok, %Case{}} = Cases.delete_case(case)

      deleted_case = Repo.get!(DeletedCase, case.id)
      assert deleted_case != nil
      assert deleted_case.id == case.id
    end

    test "change_case/1 returns a case changeset" do
      case = case_fixture()
      assert %Ecto.Changeset{} = Cases.change_case(case)
    end

    test "get_year_from_id/1 extracts year from case name" do
      case_with_year = %Case{name: "EB123-2024"}
      case_without_year = %Case{name: "EB123"}

      assert Cases.get_year_from_id(case_with_year) == 2024
      assert Cases.get_year_from_id(case_without_year) == nil
    end

    test "get_year_from_occurred/1 extracts year from occurred_at field" do
      case_with_occurred = %Case{occurred_at: ~U[2023-01-01 00:00:00Z]}
      case_without_occurred = %Case{occurred_at: nil}

      assert Cases.get_year_from_occurred(case_with_occurred) == 2023
      assert Cases.get_year_from_occurred(case_without_occurred) == nil
    end

    test "get_year/1 returns year using different strategies" do
      case_with_id = %Case{name: "EB123-2024", occurred_at: ~U[2023-01-01 00:00:00Z]}
      case_with_occurred = %Case{name: "EB123", occurred_at: ~U[2023-01-01 00:00:00Z]}
      case_without_year = %Case{name: "EB123", occurred_at: nil}

      assert Cases.get_year(case_with_id) == 2024
      assert Cases.get_year(case_with_occurred) == 2023
      assert Cases.get_year(case_without_year) == nil
    end

    test "get_year_from_id/1 returns nil for multiple names or slash" do
      case_with_multiple_ids = %Case{name: "EB123-2024/AB456-2025"}
      case_with_slash_ids = %Case{name: "EB123 - AB456 / 2025"}
      case_with_slash = %Case{name: "EB123/2024"}

      assert Cases.get_year_from_id(case_with_multiple_ids) == nil
      assert Cases.get_year_from_id(case_with_slash_ids) == nil
      assert Cases.get_year_from_id(case_with_slash) == nil
    end

    test "delete_case/1 deletes a case with positions" do
      case_with_positions = case_fixture()
      position_fixture(%{case_id: case_with_positions.id})

      case = Cases.get_case!(case_with_positions.id)
      assert Repo.preload(case, :positions).positions != []

      assert {:ok, %Case{}} = Cases.delete_case(case_with_positions)
      assert_raise Ecto.NoResultsError, fn -> Cases.get_case!(case_with_positions.id) end

      assert_raise Ecto.NoResultsError, fn ->
        Repo.get_by!(Positions.Position, case_id: case_with_positions.id)
      end
    end

    test "get_cases/1 returns cases based on provided IDs" do
      case1 = case_fixture()
      case2 = case_fixture()
      case3 = case_fixture()

      cases = Cases.get_cases([case1.id, case2.id])
      assert length(cases) == 2
      assert Enum.map(cases, & &1.id) |> Enum.sort() == [case1.id, case2.id] |> Enum.sort()

      cases = Cases.get_cases([case1.id, case2.id, case3.id])
      assert length(cases) == 3

      assert Enum.map(cases, & &1.id) |> Enum.sort() ==
               [case1.id, case2.id, case3.id] |> Enum.sort()
    end

    test "list_positions_for_case/1 returns positions for a given case name" do
      case = case_fixture()

      position1 =
        position_fixture(%{
          case_id: case.id,
          lat: 10.0,
          lon: 20.0,
          timestamp: ~N[2023-01-01 10:00:00]
        })

      position2 =
        position_fixture(%{
          case_id: case.id,
          lat: 30.0,
          lon: 40.0,
          timestamp: ~N[2023-01-02 14:30:00]
        })

      positions = Cases.list_positions_for_case(case.id)
      assert length(positions) == 2

      assert Enum.map(positions, & &1.id) |> Enum.sort() ==
               [position1.id, position2.id] |> Enum.sort()

      assert Enum.all?(positions, &(&1.short_code != nil))
    end

    test "list_cases/1 returns cases using Flop" do
      case_fixture(%{name: "DC0001-2022"})
      case_fixture(%{name: "DC0002-2022"})
      case_fixture(%{name: "AP0003-2022"})

      params = %{filters: [%{field: :name, op: :=~, value: "DC"}], order_by: [:name], limit: 2}
      {:ok, {cases, _meta}} = Cases.list_cases(params)

      assert length(cases) == 2
      assert Enum.map(cases, & &1.name) == ["DC0001-2022", "DC0002-2022"]

      params = %{filters: [%{field: :name, op: :=~, value: "Non-existent"}]}
      {:ok, {cases, _meta}} = Cases.list_cases(params)

      assert cases == []
    end

    test "list_cases/1 with invalid params returns error tuple" do
      case_fixture(%{name: "DC0001-2022"})
      case_fixture(%{name: "DC0002-2022"})
      case_fixture(%{name: "AP0003-2022"})

      invalid_params = %{filters: [%{field: :invalid_field, op: :=, value: "Some Value"}]}
      {:error, _changeset} = Cases.list_cases(invalid_params)
    end

    test "can delete case with case_nationalities, positions etc..." do
      case = case_fixture()

      case_nationality =
        case_nationality_fixture(%{case_id: case.id})

      position =
        position_fixture(%{
          case_id: case.id,
          lat: 10.0,
          lon: 20.0,
          timestamp: ~N[2023-01-01 10:00:00]
        })

      assert {:ok, deleted_case} = Cases.delete_case(case)
      assert deleted_case.id == case.id

      assert_raise Ecto.NoResultsError, fn -> Cases.get_case!(case.id) end

      assert_raise Ecto.NoResultsError, fn ->
        CaseNationalities.get_case_nationality!(case.id, case_nationality.country)
      end

      assert_raise Ecto.NoResultsError, fn -> Positions.get_position!(position.id) end
    end

    test "cannot set duplicate names" do
      case_fixture(%{name: "DC0001-2022"})

      {:error, changeset} =
        Cases.create_case(%{
          name: "DC0001-2022",
          status: :closed,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      assert "There is already a case with one of these identifiers" in errors_on(changeset).name
    end

    test "cannot set duplicate names with multiple names" do
      case_fixture(%{name: "DC0001-2022"})
      case_fixture(%{name: "AP0002-2022 / DC0003-2022"})

      {:error, changeset} =
        Cases.create_case(%{
          name: "DC0001-2022 / AP0005-2022",
          status: :closed,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      assert "There is already a case with one of these identifiers" in errors_on(changeset).name

      {:error, changeset} =
        Cases.create_case(%{
          name: "DC0003-2022",
          status: :closed,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      assert "There is already a case with one of these identifiers" in errors_on(changeset).name

      {:error, changeset} =
        Cases.create_case(%{
          name: "DC0003-2022 / AP0007-2022",
          status: :closed,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      assert "There is already a case with one of these identifiers" in errors_on(changeset).name
    end

    test "allows distinct case names where one is a prefix of another (DC vs ADC scenario)" do
      {:ok, adc_case} =
        Cases.create_case(%{
          name: "ADC0038-2026",
          status: :closed,
          occurred_at: ~U[2026-01-01 10:00:00Z]
        })

      {:ok, dc_case} =
        Cases.create_case(%{
          name: "DC0038-2026",
          status: :closed,
          occurred_at: ~U[2026-01-02 10:00:00Z]
        })

      assert adc_case == Cases.get_case_by_name!("ADC0038-2026")
      assert dc_case == Cases.get_case_by_name!("DC0038-2026")
    end

    test "cannot set invalid names" do
      {:error, changeset} = Cases.create_case(%{name: "Invalid Name"})
      assert errors_on(changeset).name != []

      {:error, changeset} =
        Cases.create_case(%{
          name: "",
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      assert "can't be blank" in errors_on(changeset).name
    end

    test "case name format validation" do
      # Valid formats
      {:ok, _} =
        Cases.create_case(%{
          name: "AP0001-2024",
          status: :open,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      {:ok, _} =
        Cases.create_case(%{
          name: "EB1234-2024",
          status: :open,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      {:ok, _} =
        Cases.create_case(%{
          name: "DC0001.12-2024",
          status: :open,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      {:ok, _} =
        Cases.create_case(%{
          name: "3SC0001-2024",
          status: :open,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      # Invalid formats
      {:error, changeset} =
        Cases.create_case(%{
          name: "XX0001-2024",
          status: :open,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      assert errors_on(changeset).name |> List.first() =~ "Identifiers must be a prefix"

      {:error, changeset} =
        Cases.create_case(%{
          name: "AP123-2024",
          status: :open,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      assert errors_on(changeset).name |> List.first() =~ "Identifiers must be a prefix"

      {:error, changeset} =
        Cases.create_case(%{
          name: "AP0001.123-2024",
          status: :open,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      assert errors_on(changeset).name |> List.first() =~ "Identifiers must be a prefix"

      {:error, changeset} =
        Cases.create_case(%{
          name: "AP0001-24",
          status: :open,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      assert errors_on(changeset).name |> List.first() =~ "Identifiers must be a prefix"

      {:error, changeset} =
        Cases.create_case(%{
          name: "AP0001-2024-extra",
          status: :open,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      assert errors_on(changeset).name |> List.first() =~ "Identifiers must be a prefix"
    end

    test "multiple valid ids separated by / are permitted" do
      {:ok, case1} =
        Cases.create_case(%{
          name: "DC0001-2002 / AP0002-2022",
          status: :closed,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      assert case1.name == "DC0001-2002 / AP0002-2022"

      {:error, changeset} = Cases.create_case(%{name: "Invalid/Name-2022"})
      assert errors_on(changeset).name != []
    end

    test "date validation checks for dates before 2019" do
      {:error, changeset} =
        Cases.create_case(%{name: "DC0001-2022", occurred_at: ~U[2018-12-31 23:59:59Z]})

      assert "Date must be 2019 or later" in errors_on(changeset).occurred_at
    end

    test "date validation checks for dates too far in the future" do
      future_date = Date.add(Date.utc_today(), 31) |> DateTime.new!(~T[00:00:00], "Etc/UTC")
      {:error, changeset} = Cases.create_case(%{name: "DC0001-2022", occurred_at: future_date})
      assert "Date is in the future" in errors_on(changeset).occurred_at
    end

    test "date validation checks for valid dates" do
      valid_date = DateTime.utc_now() |> DateTime.add(-1, :day)

      {:ok, _case} =
        Cases.create_case(%{name: "DC0001-2022", occurred_at: valid_date, status: :open})
    end

    test "date validation checks for date difference validation" do
      base_date = ~U[2023-01-01 12:00:00Z]

      {:error, changeset} =
        Cases.create_case(%{
          name: "DC0001-2022",
          occurred_at: base_date,
          alerted_at: DateTime.add(base_date, 31, :day),
          status: "open"
        })

      assert "Date cannot be more than 30 days apart from alerted_at" in errors_on(changeset).occurred_at
    end

    test "date validation checks for multiple valid date fields" do
      base_date = ~U[2023-01-01 12:00:00Z]

      {:ok, _case} =
        Cases.create_case(%{
          name: "DC0001-2022",
          occurred_at: base_date,
          alerted_at: DateTime.add(base_date, 1, :day),
          departed_at: DateTime.add(base_date, 2, :day),
          arrived_at: DateTime.add(base_date, 3, :day),
          status: "open"
        })
    end

    test "date validation checks for one invalid date among multiple date fields" do
      base_date = ~U[2023-01-01 12:00:00Z]

      {:error, changeset} =
        Cases.create_case(%{
          name: "DC0001-2022",
          occurred_at: base_date,
          alerted_at: DateTime.add(base_date, 1, :day),
          departed_at: DateTime.add(base_date, 2, :day),
          arrived_at: DateTime.add(base_date, 35, :day),
          status: "open"
        })

      assert "Date cannot be more than 30 days apart from occurred_at" in errors_on(changeset).arrived_at
    end

    test "date validation requires arrived_at to be after or equal to occurred_at" do
      {:error, changeset} =
        Cases.create_case(%{
          name: "DC0001-2022",
          occurred_at: ~U[2023-01-02 12:00:00Z],
          arrived_at: ~U[2023-01-01 12:00:00Z],
          status: "open"
        })

      assert "Arrival time must be after or equal to occurred_at" in errors_on(changeset).arrived_at
    end

    test "date validation allows arrived_at equal to occurred_at" do
      base_date = ~U[2023-01-01 12:00:00Z]

      {:ok, _case} =
        Cases.create_case(%{
          name: "DC0001-2022",
          occurred_at: base_date,
          arrived_at: base_date,
          status: "open"
        })
    end

    test "date validation rejects positions more than 30 days from occurred_at" do
      {:error, changeset} =
        Cases.create_case(%{
          name: "DC0001-2022",
          occurred_at: ~U[2025-02-01 12:00:00Z],
          status: "open",
          positions: [%{lat: 10.0, lon: 20.0, timestamp: ~U[2025-01-01 12:00:00Z]}]
        })

      [position_changeset] = get_change(changeset, :positions)

      assert "Timestamp cannot be more than 30 days apart from occurred_at" in errors_on(
               position_changeset
             ).timestamp

      refute Map.has_key?(errors_on(changeset), :occurred_at)
    end

    test "date validation allows positions within 30 days of occurred_at" do
      {:ok, _case} =
        Cases.create_case(%{
          name: "DC0001-2022",
          occurred_at: ~U[2025-01-30 12:00:00Z],
          status: "open",
          positions: [%{lat: 10.0, lon: 20.0, timestamp: ~U[2025-01-01 12:00:00Z]}]
        })
    end

    test "date validation does not revalidate unchanged existing positions when occurred_at changes" do
      case = case_fixture()
      position_fixture(%{case_id: case.id, timestamp: ~U[2024-03-10 10:00:00Z]})

      assert {:ok, _case} = Cases.update_case(case, %{occurred_at: ~U[2025-02-01 12:00:00Z]})
    end

    test "get_case_by_url/1 finds case by URL" do
      case1 = case_fixture(%{name: "DC0301-2024", urls: "https://example.com/thread123"})

      assert Cases.get_case_by_url("https://example.com/thread123") == case1
      assert Cases.get_case_by_url("https://example.com/notfound") == nil

      case2 = case_fixture(%{name: "DC0302-2024", internal_url: "https://example.com/thread456"})

      assert Cases.get_case_by_url("https://example.com/thread456") == case2
      assert Cases.get_case_by_url("https://example.com/notfound") == nil
    end

    test "get_cases_by_name/1 returns cases with matching name" do
      # Create multiple cases with different names
      case1 = case_fixture(%{name: "DC0001-2024"})
      _case2 = case_fixture(%{name: "AP0002-2024"})
      case3 = case_fixture(%{name: "DC0003-2024"})

      # Test exact match
      assert Cases.get_cases_by_name("DC0001-2024") == [case1]

      # Test partial match (prefix)
      cases = Cases.get_cases_by_name("DC")
      assert length(cases) == 2
      assert Enum.map(cases, & &1.id) |> Enum.sort() == [case1.id, case3.id] |> Enum.sort()

      # Test non-existent case
      assert Cases.get_cases_by_name("XX0001-2024") == []

      # Test case with multiple names
      case4 = case_fixture(%{name: "DC0004-2024 / AP0005-2024"})
      assert Cases.get_cases_by_name("DC0004") == [case4]
      assert Cases.get_cases_by_name("AP0005") == [case4]
    end

    test "Can add a position to a case" do
      case = case_fixture() |> Repo.preload(:positions)
      assert case.positions == []

      {:ok, _updated_case} =
        Cases.update_case(case, %{
          positions: [%{lat: 10.0, lon: 20.0, timestamp: ~N[2024-03-10 10:00:00]}]
        })

      updated_case = Cases.get_case!(case.id)
      assert length(updated_case.positions) == 1
    end

    test "Adding a position to a case always updates the cases updated_at" do
      # First add a position through a Case changeset
      case = case_fixture() |> Repo.preload(:positions)
      Process.sleep(2000)

      Cases.update_case(case, %{
        positions: [%{lat: 10.0, lon: 20.0, timestamp: ~N[2024-03-10 10:00:00]}]
      })

      updated_case = Cases.get_case!(case.id)
      assert case.updated_at != updated_case.updated_at

      # Now add a position through the Position changeset
      Process.sleep(1000)
      position = position_fixture(%{case_id: case.id})

      updated_case = Cases.get_case!(case.id)
      assert position.updated_at == updated_case.updated_at
    end

    test "count_cases_to_document_by_month/0 returns counts grouped by month" do
      # To document
      case_fixture(%{status: :open, occurred_at: ~U[2024-03-01 10:00:00Z]})
      case_fixture(%{status: :ready_for_documentation, occurred_at: ~U[2024-03-15 10:00:00Z]})
      case_fixture(%{status: :queued, occurred_at: ~U[2024-02-01 10:00:00Z]})
      # Not to document
      case_fixture(%{status: :ready_for_review, occurred_at: ~U[2024-03-01 10:00:00Z]})

      result = Cases.count_cases_to_document_by_month()
      assert result == [{~D[2024-03-01], 2}, {~D[2024-02-01], 1}]
    end

    test "count_cases_to_review_by_month/0 returns counts grouped by month" do
      # To review
      case_fixture(%{status: :ready_for_review, occurred_at: ~U[2024-03-01 10:00:00Z]})
      case_fixture(%{status: :ready_for_review, occurred_at: ~U[2024-03-15 10:00:00Z]})
      case_fixture(%{status: :ready_for_review, occurred_at: ~U[2024-02-01 10:00:00Z]})
      # Not to review
      case_fixture(%{status: :open, occurred_at: ~U[2024-03-01 10:00:00Z]})

      result = Cases.count_cases_to_review_by_month()
      assert result == [{~D[2024-03-01], 2}, {~D[2024-02-01], 1}]
    end

    test "get_next_case/2 returns next case to review by chat_date" do
      # Create cases in reverse order of chat_date
      case3 = case_fixture(%{status: :ready_for_review, chat_date: ~U[2024-03-03 10:00:00Z]})
      case2 = case_fixture(%{status: :ready_for_review, chat_date: ~U[2024-03-02 10:00:00Z]})
      case1 = case_fixture(%{status: :ready_for_review, chat_date: ~U[2024-03-01 10:00:00Z]})

      # Test getting next case
      assert Cases.get_next_case(case1, :review, 2024, 3) == case2
      assert Cases.get_next_case(case2, :review, 2024, 3) == case3
      assert Cases.get_next_case(case3, :review, 2024, 3) == nil
    end

    test "get_next_case/2 skips cases with different status" do
      case1 = case_fixture(%{status: :ready_for_review, chat_date: ~U[2024-03-01 10:00:00Z]})
      _case2 = case_fixture(%{status: :open, chat_date: ~U[2024-03-02 10:00:00Z]})
      case3 = case_fixture(%{status: :ready_for_review, chat_date: ~U[2024-03-03 10:00:00Z]})

      assert Cases.get_next_case(case1, :review, 2024, 3) == case3
    end

    test "get_next_case/2 returns nil when no next case exists" do
      case1 = case_fixture(%{status: :ready_for_review, chat_date: ~U[2024-03-01 10:00:00Z]})
      assert Cases.get_next_case(case1, :review, 2024, 3) == nil
    end

    # test "get_next_case/2 handles missing chat_date correctly" do
    #   # Create cases in reverse order of chat_date
    #   case3 =
    #     case_fixture(%{status: :ready_for_documentation, chat_date: ~U[2024-03-03 10:00:00Z]})

    #   case2 =
    #     case_fixture(%{status: :ready_for_documentation, chat_date: ~U[2024-03-02 10:00:00Z]})

    #   case1 =
    #     case_fixture(%{status: :ready_for_documentation, chat_date: nil})

    #   # Test getting next case
    #   assert Cases.get_next_case(case1, :documentation, 2024, 3) == case2
    #   assert Cases.get_next_case(case2, :documentation, 2024, 3) == case3
    #   assert Cases.get_next_case(case3, :documentation, 2024, 3) == nil
    # end
  end

  describe "role-aware status changes" do
    test "ops, ops_admin, and user roles cannot set restricted statuses" do
      case = case_fixture(%{status: :open})

      for role <- [:ops, :ops_admin, :user],
          status <- [:closed, :queued, :ready_for_review] do
        scope = %{role: role} |> user_fixture() |> Scope.for_user()

        assert {:error, changeset} = Cases.update_case(scope, case, %{status: status})
        assert "is not allowed for your role" in errors_on(changeset).status
        assert Cases.get_case!(case.id).status == :open
      end
    end

    test "restricted roles can use the normal statuses and retain the current status" do
      scope = %{role: :ops_admin} |> user_fixture() |> Scope.for_user()
      case = case_fixture(%{status: :closed})

      assert {:ok, retained_case} =
               Cases.update_case(scope, case, %{status: :closed, notes: "Retained status"})

      assert retained_case.status == :closed
      assert retained_case.notes == "Retained status"

      assert {:ok, open_case} = Cases.update_case(scope, retained_case, %{status: :open})
      assert open_case.status == :open

      assert {:ok, documentation_case} =
               Cases.update_case(scope, open_case, %{status: :ready_for_documentation})

      assert documentation_case.status == :ready_for_documentation
    end

    test "admin and documentation roles can set every status" do
      for role <- [:admin, :documentation],
          status <- Ecto.Enum.values(Case, :status) do
        scope = %{role: role} |> user_fixture() |> Scope.for_user()
        case = case_fixture(%{status: :open})

        assert {:ok, updated_case} = Cases.update_case(scope, case, %{status: status})
        assert updated_case.status == status
      end
    end

    test "role-aware create rejects a restricted status" do
      scope = %{role: :ops} |> user_fixture() |> Scope.for_user()

      assert {:error, changeset} = Cases.create_case(scope, %{@valid_attrs | status: :queued})
      assert "is not allowed for your role" in errors_on(changeset).status
    end

    test "trusted create remains able to set a restricted status" do
      assert {:ok, case} = Cases.create_case(%{@valid_attrs | status: :queued})
      assert case.status == :queued
    end
  end

  describe "get_lkp_of_case/1" do
    test "returns nil for a case with no positions" do
      case_without_positions = case_fixture()
      assert Cases.get_lkp_of_case(case_without_positions) == nil
    end

    test "returns the position for a case with one position" do
      case_with_one_position = case_fixture()
      position = position_fixture(%{case_id: case_with_one_position.id})
      assert Cases.get_lkp_of_case(case_with_one_position).id == position.id
    end

    test "returns the latest position for a case with multiple positions" do
      case_with_positions = case_fixture()

      _position1 =
        position_fixture(%{
          case_id: case_with_positions.id,
          timestamp: ~N[2023-01-01 10:00:00]
        })

      position2 =
        position_fixture(%{
          case_id: case_with_positions.id,
          timestamp: ~N[2023-01-01 12:00:00]
        })

      assert Cases.get_lkp_of_case(case_with_positions).id == position2.id
    end
  end
end
