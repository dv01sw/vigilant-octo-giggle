defmodule CaseManagerWeb.Components.CaseCardComponentTest do
  use CaseManagerWeb.ConnCase, async: true

  import CaseManager.CasesFixtures
  import CaseManager.PositionsFixtures
  import CaseManagerWeb.LoginUtils
  import Phoenix.LiveViewTest

  alias CaseManager.Accounts.Scope
  alias CaseManagerWeb.Components.CaseCardComponent

  test "the dashboard card for a case with people on board and a position links to the case", %{
    conn: conn
  } do
    %{conn: conn} = login_admin(%{conn: conn})
    case_record = case_fixture(%{pob_total: 12, boat_type: :rubber, outcome: :unknown})

    position_fixture(%{
      case_id: case_record.id,
      timestamp: case_record.occurred_at,
      lat: 35.0,
      lon: 12.0
    })

    {:ok, view, _html} = live(conn, ~p"/dashboard")
    assert has_element?(view, "#cases a[href='/cases/#{case_record.id}']")
    assert has_element?(view, "#cases", "POB: 12")
    assert has_element?(view, "#cases", "LKP:")
  end

  test "a compact case card shows status and falls back when the occurrence date is absent", %{
    conn: conn
  } do
    %{user: user} = login_admin(%{conn: conn})

    case_record =
      case_fixture(%{status: :closed})
      |> CaseManager.Cases.preload_assoc()
      |> Map.put(:occurred_at, nil)

    html =
      render_component(CaseCardComponent, %{
        id: "compact-case",
        case: case_record,
        size: :small,
        patch_prefix: "/cases",
        current_scope: Scope.for_user(user)
      })

    document = LazyHTML.from_fragment(html)
    assert LazyHTML.text(LazyHTML.query(document, "#compact-case .tag-badge")) =~ ~r/closed/i
    assert Enum.any?(LazyHTML.query(document, "#compact-case a[href='/cases/#{case_record.id}']"))
  end
end
