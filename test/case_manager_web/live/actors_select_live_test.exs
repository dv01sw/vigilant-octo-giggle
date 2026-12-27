defmodule CaseManagerWeb.Components.ActorSelectComponentTest do
  use CaseManagerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import CaseManagerWeb.LoginUtils
  import CaseManager.CasesFixtures
  import CaseManager.ActorsFixtures
  alias CaseManager.Cases

  @endpoint CaseManagerWeb.Endpoint

  test "preselects actors from integer or string values in single-selection forms" do
    actor = actor_fixture(%{name: "Coast Watch", type: :frontex})

    for value <- [actor.id, to_string(actor.id), "", "unrecognized"] do
      html =
        render_component(CaseManagerWeb.Components.ActorSelectComponent, %{
          id: "single-actor",
          mode: :single,
          form: Phoenix.Component.to_form(%{"actor" => value}, as: :case),
          field_name: :actor,
          label: "Actor",
          placeholder: "Find an actor"
        })

      document = LazyHTML.from_fragment(html)
      selected = LazyHTML.query(document, "#single-actor .tag-badge")

      if value in [actor.id, to_string(actor.id)] do
        assert LazyHTML.text(selected) =~ actor.name
      else
        assert Enum.empty?(selected)
      end
    end
  end

  describe "ActorSelectComponent" do
    setup [:login_admin]

    setup do
      # Create some actors with different favorite statuses
      actor_fixture(%{name: "Adana", favorite: true})
      actor_fixture(%{name: "Frontex", favorite: true})
      actor_fixture(%{name: "Adam", favorite: true})
      actor_fixture(%{name: "CG", favorite: false})
      :ok
    end

    test "renders multiple actor select components", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      assert has_element?(view, "#case_new_actors_other")
      assert has_element?(view, "#case_new_actors_outcome")
    end

    test "shows suggestions when typing in actors_other field", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      view
      |> element("#case_new_actors_other")
      |> render_keyup(%{key: "n", value: "Adan"})

      assert has_element?(view, ".suggestion", "Adana")
    end

    test "shows suggestions when typing in actors_outcome field", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      view
      |> element("#case_new_actors_outcome")
      |> render_keyup(%{key: "o", value: "Fro"})

      assert has_element?(view, ".suggestion", "Frontex")
    end

    test "escape and click-away hide suggestions without selecting anyone", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")
      input = "#case_new_actors_other"
      render_keyup(element(view, input), %{"key" => "a", "value" => "Ada"})
      assert has_element?(view, ".suggestion", "Adana")

      render_keyup(element(view, input), %{"key" => "Escape", "value" => "Ada"})
      refute has_element?(view, ".suggestion", "Adana")

      render_keyup(element(view, input), %{"key" => "a", "value" => "Ada"})

      view
      |> with_target("[phx-click-away=hide_suggestions]:has(#{input})")
      |> render_click("hide_suggestions")

      refute has_element?(view, ".suggestion", "Adana")
      refute has_element?(view, ".tag-badge", "Adana")
    end

    test "navigates through suggestions with arrow keys", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      view
      |> element("#case_new_actors_other")
      |> render_keyup(%{key: "a", value: "Ad"})

      assert view |> has_element?(".suggestion", "Adam")
      assert view |> has_element?(".suggestion", "Adana")

      view
      |> element("#case_new_actors_other")
      |> render_keyup(%{key: "ArrowDown"})

      refute view |> has_element?(".suggestion.bg-indigo-100", "Adam")
      assert view |> has_element?(".suggestion.bg-indigo-100", "Adana")
    end

    test "adds selected actor by clicking on a suggestion", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      view
      |> element("#case_new_actors_other")
      |> render_keyup(%{key: "a", value: "Ad"})

      assert view |> has_element?(".suggestion", "Adam")

      view
      |> element(".suggestion", "Adam")
      |> render_click()

      assert has_element?(view, ".tag-badge", "Adam")
      # Suggestions should be hidden after selection
      refute has_element?(view, ".suggestion", "Adam")
    end

    test "adds selected actor with enter key", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      view
      |> element("#case_new_actors_other")
      |> render_keyup(%{key: "m", value: "Adam"})

      view
      |> element("#case_new_actors_other")
      |> render_keyup(%{key: "Enter", value: "Adam"})

      assert has_element?(view, ".tag-badge", "Adam")
    end

    test "removes actor when clicking remove button", %{conn: conn} do
      # Create a case with an initial actor
      actor = actor_fixture(%{name: "Adam33"})
      case = case_fixture(%{actors_other: [actor]})

      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      # Verify initial actor is displayed
      assert has_element?(view, ".tag-badge", "Adam33")

      # Remove the actor
      view
      |> element("button[phx-click='remove_value']")
      |> render_click()

      # Verify actor is removed from view
      refute has_element?(view, ".tag-badge", "Adam33")

      # Submit the form
      view
      |> form("#case-form", case: %{})
      |> render_submit()

      # Verify actor is removed from database
      updated_case = Cases.get_case!(case.id) |> Cases.preload_assoc()
      assert Enum.empty?(updated_case.actors_other)
    end

    test "actors remain unchanged when modifying other attributes", %{conn: conn} do
      # Create a case with initial actors
      actor1 = actor_fixture(%{name: "Adam22"})
      actor2 = actor_fixture(%{name: "Bob22"})

      case =
        case_fixture(%{
          actors_other: [actor1, actor2],
          notes: "Original notes"
        })

      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      # Verify initial actors are displayed
      assert has_element?(view, ".tag-badge", "Adam22")
      assert has_element?(view, ".tag-badge", "Bob22")

      # Modify only the notes field
      view
      |> form("#case-form", case: %{notes: "Updated notes"})
      |> render_submit()

      # Verify the database was updated with new notes but actors remain unchanged
      updated_case = Cases.get_case!(case.id) |> Cases.preload_assoc()
      assert updated_case.notes == "Updated notes"
      assert Enum.map(updated_case.actors_other, & &1.name) |> Enum.sort() == ["Adam22", "Bob22"]
    end

    test "keeps separate state for different actor fields", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      # Add actor to actors_other
      view
      |> element("#case_new_actors_other")
      |> render_keyup(%{key: "m", value: "Adam"})

      view
      |> element("#case_new_actors_other")
      |> render_keyup(%{key: "Enter", value: "Adam"})

      # Add different actor to actors_outcome
      view
      |> element("#case_new_actors_outcome")
      |> render_keyup(%{key: "a", value: "Adana"})

      view
      |> element("#case_new_actors_outcome")
      |> render_keyup(%{key: "Enter", value: "Adana"})

      assert has_element?(view, ".tag-badge", "Adam")
      assert has_element?(view, ".tag-badge", "Adana")
    end

    test "saves case with selected actors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      # Add actors to both fields
      view
      |> element("#case_new_actors_other")
      |> render_keyup(%{key: "N", value: "NGO"})

      view
      |> element("#case_new_actors_other")
      |> render_keyup(%{key: "Enter", value: "NGO"})

      view
      |> element("#case_new_actors_outcome")
      |> render_keyup(%{key: "a", value: "Frontex"})

      view
      |> element("#case_new_actors_outcome")
      |> render_keyup(%{key: "Enter", value: "Frontex"})

      attrs = %{name: "DC0011-2023", occurred_at: ~U[2023-01-01 10:00:00Z]}

      assert {:ok, _view, html} =
               view
               |> form("#case-form", case: attrs)
               |> render_submit()
               |> follow_redirect(conn)

      assert html =~ "Case created successfully"

      case = Cases.get_cases_by_name(attrs.name) |> Cases.preload_assoc() |> hd()
      assert length(case.actors_other) == 1
      assert length(case.actors_outcome) == 1
    end

    test "saves case correctly when all actors are removed", %{conn: conn} do
      # Create a case with initial actors
      actor1 = actor_fixture(%{name: "Actor1"})
      actor2 = actor_fixture(%{name: "Actor2"})
      case = case_fixture(%{actors_other: [actor1, actor2]})

      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      # Verify initial actors are displayed
      assert has_element?(view, ".tag-badge", "Actor1")
      assert has_element?(view, ".tag-badge", "Actor2")

      # Remove actors one by one using their specific indices
      view
      |> element("button[phx-click='remove_value'][phx-value-index='1']")
      |> render_click()

      view
      |> element("button[phx-click='remove_value'][phx-value-index='0']")
      |> render_click()

      # Submit the form
      view
      |> form("#case-form", case: %{})
      |> render_submit()

      # Verify actors are removed in database
      updated_case = Cases.get_case!(case.id) |> Cases.preload_assoc()
      assert Enum.empty?(updated_case.actors_other)
    end

    test "correctly reflects when all actors are removed from form", %{conn: conn} do
      # Create a case with initial actors
      actor1 = actor_fixture(%{name: "Actor1"})
      actor2 = actor_fixture(%{name: "Actor2"})
      case = case_fixture(%{actors_other: [actor1, actor2]})

      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      # Verify initial actors are displayed
      assert has_element?(view, ".tag-badge", "Actor1")
      assert has_element?(view, ".tag-badge", "Actor2")

      # Remove actors one by one using their specific indices
      view
      |> element("button[phx-click='remove_value'][phx-value-index='1']")
      |> render_click()

      view
      |> element("button[phx-click='remove_value'][phx-value-index='0']")
      |> render_click()

      # Verify no actors are displayed in the form
      refute has_element?(view, ".tag-badge", "Actor1")
      refute has_element?(view, ".tag-badge", "Actor2")
    end
  end
end
