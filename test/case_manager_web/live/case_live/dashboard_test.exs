defmodule CaseManagerWeb.CaseLive.DashboardTest do
  use CaseManagerWeb.ConnCase, async: true

  import CaseManager.CasesFixtures
  import CaseManagerWeb.LoginUtils
  import Phoenix.LiveViewTest

  setup :login_admin

  test "renders existing cases and shows cases received after mounting", %{conn: conn} do
    existing = case_fixture()
    {:ok, dashboard, _html} = live(conn, ~p"/dashboard")
    assert has_element?(dashboard, "a[href='/cases/#{existing.id}']")

    created = case_fixture()
    send(dashboard.pid, {:case_created, created})
    assert has_element?(dashboard, "a[href='/cases/#{created.id}']")
  end

  test "opens the case creation form from the dashboard", %{conn: conn} do
    {:ok, dashboard, _html} = live(conn, ~p"/dashboard/new")
    assert has_element?(dashboard, "#case-form")
  end

  test "opens the current case in the dashboard edit dialog", %{conn: conn} do
    existing = case_fixture()
    assert {:ok, dashboard, _html} = live(conn, ~p"/dashboard/#{existing}/edit")
    assert has_element?(dashboard, "#case-modal #case-form")
    assert has_element?(dashboard, "#case-form input[value='#{existing.name}']")
  end

  test "deletes an open case from the dashboard", %{conn: conn} do
    existing = case_fixture()
    {:ok, dashboard, _html} = live(conn, ~p"/dashboard")

    render_click(dashboard, "delete", %{"id" => existing.id})
    refute has_element?(dashboard, "a[href='/cases/#{existing.id}']")
    assert_raise Ecto.NoResultsError, fn -> CaseManager.Cases.get_case!(existing.id) end
  end

  @tag capture_log: true
  test "a read-only dashboard user cannot delete a case via its callback" do
    existing = case_fixture()

    scope =
      CaseManager.Accounts.Scope.for_user(%CaseManager.Accounts.User{
        role: :readonly,
        email: "reader@example.org"
      })

    socket = %Phoenix.LiveView.Socket{
      assigns: %{__changed__: %{}, current_scope: scope, flash: %{}}
    }

    assert {:noreply, denied} =
             CaseManagerWeb.CaseLive.Dashboard.handle_event(
               "delete",
               %{"id" => existing.id},
               socket
             )

    assert Phoenix.Flash.get(denied.assigns.flash, :error) == "Method not allowed"
    assert CaseManager.Cases.get_case!(existing.id).id == existing.id
  end

  test "removes a closed case and omits newly created closed cases", %{conn: conn} do
    existing = case_fixture()
    {:ok, dashboard, _html} = live(conn, ~p"/dashboard")
    assert has_element?(dashboard, "a[href='/cases/#{existing.id}']")

    assert {:ok, closed} = CaseManager.Cases.update_case(existing, %{status: :closed})
    send(dashboard.pid, {:case_updated, closed})
    refute has_element?(dashboard, "a[href='/cases/#{existing.id}']")

    created = case_fixture(%{status: :closed})
    send(dashboard.pid, {:case_created, created})
    refute has_element?(dashboard, "a[href='/cases/#{created.id}']")
  end
end
