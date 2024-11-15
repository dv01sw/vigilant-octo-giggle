defmodule CaseManagerWeb.Components.ActorSelectComponentTest do
  use CaseManagerWeb.ConnCase

  import Phoenix.LiveViewTest
  import CaseManagerWeb.LoginUtils
  import CaseManager.CasesFixtures
  import CaseManager.ActorsFixtures
  alias CaseManager.Cases

  require Logger

  @endpoint CaseManagerWeb.Endpoint
  describe "ActorSelectComponent" do
    setup [:login]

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
      |> render_keydown(%{key: "n", value: "Adan"})

      assert has_element?(view, ".suggestion", "Adana")
    end

    test "shows suggestions when typing in actors_outcome field", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      view
      |> element("#case_new_actors_outcome")
      |> render_keydown(%{key: "o", value: "Fro"})

      assert has_element?(view, ".suggestion", "Frontex")
    end

    test "navigates through suggestions with arrow keys", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      view
      |> element("#case_new_actors_other")
      |> render_keydown(%{key: "a", value: "Ad"})

      assert view |> has_element?(".suggestion", "Adam")
      assert view |> has_element?(".suggestion", "Adana")

      view
      |> element("#case_new_actors_other")
      |> render_keydown(%{key: "ArrowDown"})

      refute view |> has_element?(".suggestion.bg-indigo-200", "Adam")
      assert view |> has_element?(".suggestion.bg-indigo-200", "Adana")
    end

    test "adds selected actor with enter key", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      view
      |> element("#case_new_actors_other")
      |> render_keydown(%{key: "m", value: "Adam"})

      view
      |> element("#case_new_actors_other")
      |> render_keydown(%{key: "Enter", value: "Adam"})

      assert has_element?(view, ".tag-badge", "Adam")
    end

    ## TODO this is borken in the implementation
    test "removes actor when clicking remove button", %{conn: conn} do
      case = case_fixture()
      {:ok, view, _html} = live(conn, ~p"/cases/#{case}/edit")

      view
      |> element("#case_new_actors_other")
      |> render_keydown(%{key: "m", value: "Adam"})

      view
      |> element("#case_new_actors_other")
      |> render_keydown(%{key: "Enter", value: "Adam"})

      view
      |> element("button[phx-click='remove_actor']")
      |> render_click()

      refute has_element?(view, ".tag-badge", "Adam")
    end

    test "keeps separate state for different actor fields", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      # Add actor to actors_other
      view
      |> element("#case_new_actors_other")
      |> render_keydown(%{key: "m", value: "Adam"})

      view
      |> element("#case_new_actors_other")
      |> render_keydown(%{key: "Enter", value: "Adam"})

      # Add different actor to actors_outcome
      view
      |> element("#case_new_actors_outcome")
      |> render_keydown(%{key: "a", value: "Adana"})

      view
      |> element("#case_new_actors_outcome")
      |> render_keydown(%{key: "Enter", value: "Adana"})

      assert has_element?(view, ".tag-badge", "Adam")
      assert has_element?(view, ".tag-badge", "Adana")
    end

    test "saves case with selected actors", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/cases/new")

      # Add actors to both fields
      view
      |> element("#case_new_actors_other")
      |> render_keydown(%{key: "a", value: "NGO"})

      view
      |> element("#case_new_actors_other")
      |> render_keydown(%{key: "Enter", value: "NGO"})

      view
      |> element("#case_new_actors_outcome")
      |> render_keydown(%{key: "a", value: "Frontex"})

      view
      |> element("#case_new_actors_outcome")
      |> render_keydown(%{key: "Enter", value: "Frontex"})

      attrs = %{name: "DC0011-2023", occurred_at: ~U[2023-01-01 10:00:00Z]}

      view
      |> form("#case-form", case: attrs)
      |> render_submit() =~ "Case created successfully"

      case = Cases.get_case_by_identifier(attrs.name) |> Cases.preload_assoc()
      assert length(case.actors_other) == 1
      assert length(case.actors_outcome) == 1
    end
  end
end
