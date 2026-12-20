defmodule CaseManagerWeb.HelpLiveTest do
  use CaseManagerWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import CaseManager.AccountsFixtures

  alias CaseManager.Accounts.User
  alias CaseManagerWeb.Components.NavigationComponent

  describe "help pages" do
    test "requires authentication", %{conn: conn} do
      assert {:error, {:redirect, %{to: "/users/log-in"}}} = live(conn, ~p"/help")
    end

    test "renders the overview guide with page navigation", %{conn: conn} do
      conn = log_in_user(conn, user_fixture(%{role: :readonly}))

      {:ok, view, _html} = live(conn, ~p"/help")

      assert has_element?(view, "#help-page")
      assert has_element?(view, "#help-sidebar a[href='/help']", "Overview")
      assert has_element?(view, "#help-sidebar a[href='/help/rest-api']", "REST API")
      assert has_element?(view, "#help-content h1", "Overview")
      assert has_element?(view, "#help-content .markdown table")
      assert has_element?(view, "#help-content .markdown img[src='/screenshots/Map.png']")
      assert has_element?(view, "#help-content .markdown img[src='/screenshots/Form.png']")
      assert has_element?(view, "#help-content .markdown h1")
    end

    test "serves overview screenshots", %{conn: conn} do
      for image <- ["Map.png", "Form.png"] do
        response = get(conn, "/screenshots/#{image}")
        assert response.status == 200
        assert ["image/png"] = Plug.Conn.get_resp_header(response, "content-type")
      end
    end

    test "renders individual guide pages", %{conn: conn} do
      conn = log_in_user(conn, user_fixture(%{role: :readonly}))

      {:ok, view, _html} = live(conn, ~p"/help/rest-api")

      assert has_element?(view, "#help-content h1", "REST API")
      assert has_element?(view, "#help-sidebar a.active[href='/help/rest-api']")
      assert has_element?(view, "#help-content .markdown h1")
    end

    test "redirects unknown pages back to help", %{conn: conn} do
      conn = log_in_user(conn, user_fixture(%{role: :readonly}))

      assert {:error, {:live_redirect, %{to: "/help"}}} = live(conn, ~p"/help/not-a-page")
    end
  end

  describe "navigation" do
    test "API users get no web navigation" do
      assert NavigationComponent.nav_items(%User{role: :api}) == []
    end

    test "puts help in advanced for roles with advanced navigation" do
      for role <- [:admin, :documentation, :documentation_light, :ops, :ops_admin] do
        items = NavigationComponent.nav_items(%User{role: role})
        advanced = Enum.find(items, &(&1.type == :group && &1.label == "Advanced"))

        assert advanced
        assert Enum.any?(advanced.items, &(&1.label == "Help" && &1.to == "/help"))
        refute Enum.any?(items, &(&1.type == :link && &1.label == "Help"))
      end
    end

    test "puts help in the top-level menu for roles without advanced navigation" do
      for role <- [:user, :readonly, :commenter, :map_only] do
        items = NavigationComponent.nav_items(%User{role: role})

        refute Enum.any?(items, &(&1.type == :group && &1.label == "Advanced"))
        assert Enum.any?(items, &(&1.type == :link && &1.label == "Help" && &1.to == "/help"))
      end
    end
  end
end
