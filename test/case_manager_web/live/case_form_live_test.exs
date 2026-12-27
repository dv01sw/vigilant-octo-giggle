defmodule CaseManagerWeb.CaseFormLiveTest do
  use CaseManagerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  alias CaseManager.Cases
  import CaseManagerWeb.LoginUtils

  import CaseManager.CasesFixtures
  import CaseManager.TagsFixtures
  import CaseManager.ActorsFixtures
  import CaseManager.PositionsFixtures

  @endpoint CaseManagerWeb.Endpoint

  describe "CaseForm" do
    setup [:login_admin]

    test "renders form for new case", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")
      assert has_element?(view, "h1", "Base data")
      assert has_element?(view, "form#case-form")
    end

    test "renders form for editing existing case", %{conn: conn} do
      case = case_fixture()
      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")
      assert has_element?(view, "h1", "Base data")
      assert has_element?(view, "form#case-form")
    end

    test "deletes the current case from the edit form", %{conn: conn} do
      case_record = case_fixture()
      {:ok, view, _html} = live(conn, ~p"/cases/#{case_record}/edit")

      view
      |> element("button[phx-click=delete]")
      |> render_click()

      assert_raise Ecto.NoResultsError, fn -> Cases.get_case!(case_record.id) end
    end

    test "validates form inputs", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      view
      |> form("#case-form", case: %{name: ""})
      |> render_change()

      assert has_element?(view, "#case-form", "can't be blank")
    end

    test "shows submitted position timestamp errors on the position row", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      view
      |> element("#case-form")
      |> render_change(%{"case" => %{"positions_sort" => ["new"]}})

      attrs = %{
        name: "AP0304-2001",
        occurred_at: ~U[2025-02-01 10:00:00Z],
        positions: %{
          "0" => %{
            short_code: "35 01 / 012 05",
            timestamp: ~U[2025-01-01 10:00:00Z]
          }
        },
        positions_sort: ["0"],
        positions_drop: [""]
      }

      result =
        view
        |> form("#case-form", case: attrs)
        |> render_submit()

      assert result =~ "Timestamp cannot be more than 30 days apart from occurred_at"
      refute result =~ "Case created successfully"
    end

    test "offers and saves Orbit as a position type", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      view
      |> element("#case-form")
      |> render_change(%{"case" => %{"positions_sort" => ["new"]}})

      assert has_element?(
               view,
               "#case-form select[name='case[positions][0][type]'] option[value='Orbit']"
             )

      attrs = %{
        name: "AP0405-2001",
        occurred_at: ~U[2023-01-01 10:00:00Z],
        positions: %{
          "0" => %{
            short_code: "35 01 / 012 05",
            timestamp: ~U[2023-01-01 10:00:00Z],
            type: "Orbit"
          }
        }
      }

      assert {:ok, _view, _html} =
               view
               |> form("#case-form", case: attrs)
               |> render_submit()
               |> follow_redirect(conn)

      case_record = Cases.get_cases_by_name(attrs.name) |> hd() |> Cases.preload_assoc()
      assert hd(case_record.positions).type == "Orbit"
    end

    test "saves new case", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      attrs = %{
        name: "AP0303-2001",
        notes: "Some notes",
        occurred_at: ~U[2023-01-01 10:00:00Z]
      }

      assert {:ok, _view, html} =
               view
               |> form("#case-form", case: attrs)
               |> render_submit()
               |> follow_redirect(conn)

      assert html =~ "Case created successfully"

      assert length(Cases.get_cases_by_name(attrs.name)) == 1
    end

    test "adds and saves a nationality row on a new case", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      render_change(element(view, "#case-form"), %{"case" => %{"nationalities_sort" => ["new"]}})

      assert has_element?(
               view,
               "#nationalities-container select[name='case[nationalities][0][country]']"
             )

      attrs = %{
        name: "AP0338-2025",
        occurred_at: ~U[2025-01-02 12:00:00Z],
        nationalities: %{"0" => %{country: "TN", count: 3}}
      }

      assert {:ok, _view, _html} =
               view |> form("#case-form", case: attrs) |> render_submit() |> follow_redirect(conn)

      assert [%{nationalities: [%{country: "TN", count: 3}]}] =
               attrs.name |> Cases.get_cases_by_name() |> Cases.preload_assoc()
    end

    test "updates existing case", %{conn: conn} do
      case = case_fixture()
      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      attrs = %{name: "EB1001-2002", notes: "Updated notes"}

      view
      |> form("#case-form", case: attrs)
      |> render_submit()

      assert_redirected(view, ~p"/cases")

      updated_case = Cases.get_case!(case.id)
      assert updated_case.name == attrs.name
      assert updated_case.notes == attrs.notes
    end

    test "can set nullable enum and integer fields back to null", %{conn: conn} do
      case =
        case_fixture(%{
          boat_type: :rubber,
          sar_zone: :sar1,
          outcome: :rescue_ngo,
          boat_number_of_engines: 2,
          pob_total: 50
        })

      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      params = %{
        "case" => %{
          "boat_type" => "unknown",
          "sar_zone" => "",
          "outcome" => "unknown",
          "boat_number_of_engines" => "",
          "pob_total" => ""
        }
      }

      view
      |> form("#case-form", params)
      |> render_submit()

      updated_case = CaseManager.Cases.get_case!(case.id)

      assert updated_case.boat_type == :unknown
      assert updated_case.sar_zone == nil
      assert updated_case.outcome == :unknown
      assert updated_case.boat_number_of_engines == nil
      assert updated_case.pob_total == nil
    end
  end

  describe "CaseForm with ops role" do
    setup [:login_ops]

    @tag capture_log: true
    test "rejects a crafted restricted status", %{conn: conn} do
      case = case_fixture(%{status: :open})
      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      html =
        view
        |> element("#case-form")
        |> render_submit(%{"case" => %{"status" => "closed"}})

      assert html =~ "is not allowed for your role"
      assert Cases.get_case!(case.id).status == :open
    end
  end

  describe "CaseForm with ops_admin role" do
    setup [:login_ops_admin]

    @tag capture_log: true
    test "rejects a crafted restricted status", %{conn: conn} do
      case = case_fixture(%{status: :open})
      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      html =
        view
        |> element("#case-form")
        |> render_submit(%{"case" => %{"status" => "ready_for_review"}})

      assert html =~ "is not allowed for your role"
      assert Cases.get_case!(case.id).status == :open
    end
  end

  describe "passengers" do
    setup [:login_docs]

    test "can add passenger", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      # Add first passenger
      view
      |> element("#case-form")
      |> render_change(%{"case" => %{"passengers_sort" => ["new"]}})

      # Add second passenger
      view
      |> element("#case-form")
      |> render_change(%{"case" => %{"passengers_sort" => ["0", "new"]}})

      # Fill in details for both passengers
      attrs = %{
        name: "AP0303-2001",
        occurred_at: ~U[2023-01-01 10:00:00Z],
        passengers: %{
          "0" => %{name: "John Doe", description: "First passenger"},
          "1" => %{name: "Jane Doe", description: "Second passenger"}
        }
      }

      assert {:ok, _view, html} =
               view
               |> form("#case-form", case: attrs)
               |> render_submit()
               |> follow_redirect(conn)

      assert html =~ "Case created successfully"

      case = Cases.get_cases_by_name("AP0303-2001") |> hd() |> Cases.preload_assoc()
      assert length(case.passengers) == 2

      passengers = Enum.sort_by(case.passengers, & &1.name)
      assert passengers |> Enum.at(0) |> Map.get(:name) == "Jane Doe"
      assert passengers |> Enum.at(0) |> Map.get(:description) == "Second passenger"
      assert passengers |> Enum.at(1) |> Map.get(:name) == "John Doe"
      assert passengers |> Enum.at(1) |> Map.get(:description) == "First passenger"
    end
  end

  describe "boat colors" do
    setup [:login_docs]

    test "adds single color to case with no colors", %{conn: conn} do
      # Create a case with no colors
      case = case_fixture(%{boat_colors: []})

      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      # Verify no colors are initially displayed
      refute has_element?(view, "#boat_colors .tag-badge")

      # Add first color
      view
      |> element("input#case_new_boat_colors")
      |> render_keyup(%{key: "e", value: "blue"})

      view
      |> element("input#case_new_boat_colors")
      |> render_keyup(%{key: "Enter", value: "blue"})

      # Verify exactly one color tag is displayed
      assert has_element?(view, "#boat_colors .tag-badge", "blue")

      # element/1 throws if it matches more than one
      assert %{selector: _selector} =
               view
               |> element("#boat_colors .tag-badge")
    end

    test "can add and remove boat colors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      # Add first color
      view
      |> element("#boat_colors input[type='text']")
      |> render_keyup(%{key: "r", value: "red"})

      view
      |> element("#boat_colors input[type='text']")
      |> render_keyup(%{key: "Enter", value: "red"})

      # Add second color
      view
      |> element("#boat_colors input[type='text']")
      |> render_keyup(%{key: "b", value: "blue"})

      view
      |> element("#boat_colors input[type='text']")
      |> render_keyup(%{key: "Enter", value: "blue"})

      # Verify both colors are displayed
      assert has_element?(view, "#boat_colors .tag-badge", "red")
      assert has_element?(view, "#boat_colors .tag-badge", "blue")

      # Find the tag badge containing "red" and click its remove button
      view
      |> element("#boat_colors button[phx-click='remove_value'][phx-value-index='new_0']")
      |> render_click()

      # Verify first color is removed but second remains
      refute has_element?(view, "#boat_colors .tag-badge", "red")
      assert has_element?(view, "#boat_colors .tag-badge", "blue")

      # Submit the form with remaining color
      attrs = %{
        name: "AP0303-2001",
        notes: "Some notes",
        occurred_at: ~U[2023-01-01 10:00:00Z]
      }

      view
      |> form("#case-form", case: attrs)
      |> render_submit()

      # Verify the color was saved to the database
      case = Cases.get_cases_by_name(attrs.name) |> hd()
      assert case.boat_colors == [:blue]
    end

    test "colors are loaded correctly when editing", %{conn: conn} do
      case = case_fixture(%{boat_colors: [:red, :blue]})

      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      # Verify both initial colors are displayed
      assert has_element?(view, "#boat_colors .tag-badge", "red")
      assert has_element?(view, "#boat_colors .tag-badge", "blue")

      # Find the remove button for the first color and click it
      view
      |> element("#boat_colors button[phx-click='remove_value'][phx-value-index='0']")
      |> render_click()

      # Add a new color
      view
      |> element("#boat_colors input[type='text']")
      |> render_keyup(%{key: "n", value: "green"})

      # Select the new color with a click (it should be at index 0 in suggestions)
      view
      |> element("#boat_colors .suggestion[phx-click='select_value'][phx-value-index='0']")
      |> render_click()

      # Submit the form
      view
      |> form("#case-form", case: %{})
      |> render_submit()

      # Verify the database was updated with the new colors
      updated_case = Cases.get_case!(case.id)
      assert Enum.sort(updated_case.boat_colors) == [:blue, :green]
    end

    test "can remove all colors", %{conn: conn} do
      case = case_fixture(%{boat_colors: [:red, :blue, :green]})

      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      # Verify initial colors are displayed
      assert has_element?(view, "#boat_colors", "red")
      assert has_element?(view, "#boat_colors", "blue")
      assert has_element?(view, "#boat_colors", "green")

      # Remove all colors by clicking their remove buttons (from last to first to keep indexes stable)
      for idx <- [2, 1, 0] do
        view
        |> element("#boat_colors button[phx-click='remove_value'][phx-value-index='#{idx}']")
        |> render_click()
      end

      # Verify no colors remain in the view
      refute has_element?(view, "#boat_colors .tag-badge", "red")
      refute has_element?(view, "#boat_colors .tag-badge", "blue")
      refute has_element?(view, "#boat_colors .tag-badge", "green")

      # Submit the form
      view
      |> form("#case-form", case: %{})
      |> render_submit()

      # Verify the database was updated with no colors
      updated_case = Cases.get_case!(case.id)

      assert updated_case.boat_colors == []
    end

    test "colors remain unchanged when modifying other attributes", %{conn: conn} do
      case =
        case_fixture(%{
          boat_colors: [:red, :blue],
          notes: "Original notes"
        })

      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      # Verify initial colors are displayed
      assert has_element?(view, "#boat_colors", "red")
      assert has_element?(view, "#boat_colors", "blue")

      # Modify only the notes field
      view
      |> form("#case-form", case: %{notes: "Updated notes"})
      |> render_submit()

      # Verify the database was updated with new notes but colors remain unchanged
      updated_case = Cases.get_case!(case.id)
      assert updated_case.notes == "Updated notes"
      assert Enum.sort(updated_case.boat_colors) == [:blue, :red]
    end
  end

  describe "tags" do
    setup [:login_docs]

    test "can add and remove tags", %{conn: conn} do
      tag_fixture(%{name: "existing-tag", color: "red"})

      {:ok, view, _html} = live(conn, ~p"/cases/new")

      # Add existing tag by selecting from suggestions
      view
      |> element("#tags input[type='text']")
      |> render_keyup(%{key: "g", value: "existing"})

      view
      |> element("#tags .suggestion")
      |> render_click()

      # Add new tag by typing a character and pressing enter
      view
      |> element("#tags input[type='text']")
      |> render_keyup(%{key: "n", value: "new-tag"})

      view
      |> element("#tags input[type='text']")
      |> render_keyup(%{key: "Enter", value: "new-tag"})

      # Verify both tags are displayed
      assert has_element?(view, "#tags .tag-badge", "existing-tag")
      assert has_element?(view, "#tags .tag-badge", "new-tag")

      # Click the remove button for the first tag (existing-tag)
      view
      |> element("#tags button[phx-click='remove_value'][phx-value-index='new_0']")
      |> render_click()

      # Verify first tag is removed but second remains
      refute has_element?(view, "#tags .tag-badge", "existing-tag")
      assert has_element?(view, "#tags .tag-badge", "new-tag")

      # Submit the form with remaining tag
      attrs = %{
        name: "AP0303-2001",
        notes: "Some notes",
        occurred_at: ~U[2023-01-01 10:00:00Z]
      }

      assert {:ok, _view, html} =
               view
               |> form("#case-form", case: attrs)
               |> render_submit()
               |> follow_redirect(conn)

      assert html =~ "Case created successfully"

      # Verify the tag was saved to the database
      case = Cases.get_cases_by_name(attrs.name) |> hd() |> Cases.preload_assoc()
      assert length(case.tags) == 1
      assert hd(case.tags).name == "new-tag"
    end

    test "tags are loaded correctly when editing", %{conn: conn} do
      tag1 = tag_fixture(%{name: "tag1", color: "red"})
      tag2 = tag_fixture(%{name: "tag2", color: "blue"})
      case = case_fixture() |> Cases.preload_assoc()
      {:ok, case} = Cases.update_case(case, %{tags: [tag1, tag2]})

      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      # Verify both initial tags are displayed
      assert has_element?(view, "#tags", "tag1")
      assert has_element?(view, "#tags", "tag2")

      # Click the remove button for the first tag (tag1)
      view
      |> element("#tags button[phx-click='remove_value'][phx-value-index='0']")
      |> render_click()

      # Add a new tag
      view
      |> element("#tags input[type='text']")
      |> render_keyup(%{key: "Enter", value: "new-tag"})

      # Submit the form
      view
      |> form("#case-form", case: %{})
      |> render_submit()

      # Verify the database was updated with the new tags
      updated_case = Cases.get_case!(case.id) |> Cases.preload_assoc()
      assert length(updated_case.tags) == 2
      tag_names = Enum.map(updated_case.tags, & &1.name) |> Enum.sort()
      assert tag_names == ["new-tag", "tag2"]
    end
  end

  describe "position involved actors" do
    setup [:login_docs]

    test "can select an involved actor for a new position", %{conn: conn} do
      actor = actor_fixture(%{name: "SAR Patrol", type: :state})

      {:ok, view, _html} = live(conn, ~p"/cases/new")

      view
      |> element("#case-form")
      |> render_change(%{"case" => %{"positions_sort" => ["new"]}})

      view
      |> element("#position_involved_actor_0 input[type='text']")
      |> render_keyup(%{key: "S", value: "SAR"})

      assert has_element?(view, "#position_involved_actor_0 .suggestion", "SAR Patrol")

      view
      |> element("#position_involved_actor_0 .suggestion", "SAR Patrol")
      |> render_click()

      assert has_element?(view, "#position_involved_actor_0 .tag-badge", "SAR Patrol")
      refute has_element?(view, "#position_involved_actor_0 input[type='text']")

      attrs = %{
        name: "AP0404-2001",
        occurred_at: ~U[2023-01-01 10:00:00Z],
        positions: %{
          "0" => %{
            short_code: "35 01 / 012 05",
            timestamp: ~U[2023-01-01 10:00:00Z]
          }
        }
      }

      assert {:ok, _view, html} =
               view
               |> form("#case-form", case: attrs)
               |> render_submit()
               |> follow_redirect(conn)

      assert html =~ "Case created successfully"

      case = Cases.get_cases_by_name(attrs.name) |> hd() |> Cases.preload_assoc()
      position = hd(case.positions)
      assert position.involved_actor_id == actor.id
      assert position.involved_actor.id == actor.id
    end

    test "loads and clears an existing position involved actor", %{conn: conn} do
      actor = actor_fixture(%{name: "Cleared Patrol", type: :state})
      case = case_fixture()

      position =
        position_fixture(%{
          case_id: case.id,
          involved_actor_id: actor.id,
          timestamp: ~U[2024-03-10 10:00:00Z]
        })

      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      assert has_element?(view, "#position_involved_actor_0 .tag-badge", "Cleared Patrol")

      view
      |> element(
        "#position_involved_actor_0 button[phx-click='remove_value'][phx-value-index='single']"
      )
      |> render_click()

      refute has_element?(view, "#position_involved_actor_0 .tag-badge", "Cleared Patrol")
      assert has_element?(view, "#position_involved_actor_0 input[type='text']")

      view
      |> form("#case-form", case: %{})
      |> render_submit()

      updated_case = Cases.get_case!(case.id) |> Cases.preload_assoc()
      updated_position = hd(updated_case.positions)
      assert updated_position.id == position.id
      assert updated_position.involved_actor_id == nil
    end
  end
end
