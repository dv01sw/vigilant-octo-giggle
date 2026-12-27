defmodule CaseManagerWeb.CaseFormActionsTest do
  use CaseManagerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import CaseManager.CasesFixtures
  import CaseManagerWeb.LoginUtils

  alias CaseManager.Accounts.Scope
  alias CaseManager.Cases
  alias CaseManager.Cases.Case
  alias CaseManagerWeb.CaseForm

  setup :login_admin

  test "an import changeset prepopulates the case form", %{user: user} do
    html =
      render_component(CaseForm, %{
        id: "import-case",
        action: :import,
        title: "Import case",
        case: %Case{},
        validate_now: true,
        imported_case: %{id: "original-import-id"},
        imported_from: "manual-import",
        changeset: Cases.change_case(%Case{}, %{name: "AP0330-2025"}),
        current_scope: Scope.for_user(user)
      })

    document = LazyHTML.from_fragment(html)
    assert Enum.any?(LazyHTML.query(document, "#case-form input[value='AP0330-2025']"))
    assert Enum.any?(LazyHTML.query(document, "#case-form input[value='original-import-id']"))
  end

  test "a case check can reject invalid case data", %{user: user} do
    socket = check_socket(user, case_fixture())

    assert {:noreply, result} =
             CaseForm.handle_event("save", %{"case" => %{"name" => ""}}, socket)

    assert [_ | _] = result.assigns.form[:name].errors
  end

  test "a successful case check persists the edits and notifies the parent", %{user: user} do
    case_record = case_fixture()
    socket = check_socket(user, case_record)

    assert {:noreply, result} =
             CaseForm.handle_event("save", %{"case" => %{"notes" => "Checked notes"}}, socket)

    assert_receive {CaseForm, {:saved, %{notes: "Checked notes"}}}
    assert {:live, :redirect, %{to: "/cases"}} = result.redirected
    assert Cases.get_case!(case_record.id).notes == "Checked notes"
  end

  test "accepts a caller-supplied form", %{user: user} do
    form = %Case{} |> Cases.change_case(%{name: "AP0331-2025"}) |> Phoenix.Component.to_form()

    assert {:ok, result} =
             CaseForm.update(
               %{id: "supplied-case", form: form, current_scope: Scope.for_user(user)},
               %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}}}
             )

    assert result.assigns.form[:name].value == "AP0331-2025"
  end

  defp check_socket(user, case_record) do
    {:ok, socket} =
      CaseForm.update(
        %{
          id: "check-case",
          action: :check,
          case: case_record,
          patch: "/cases",
          changeset: Cases.change_case(case_record),
          current_scope: Scope.for_user(user)
        },
        %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, flash: %{}}}
      )

    socket
  end
end
