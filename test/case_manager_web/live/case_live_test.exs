defmodule CaseManagerWeb.CaseLiveTest do
  # Async false because the PubSub test fails otherwise
  use CaseManagerWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import CaseManager.CasesFixtures
  import CaseManagerWeb.LoginUtils
  alias CaseManager.Cases
  alias CaseManager.Events

  @create_attrs %{
    name: "AP9001-2022",
    notes: "some notes",
    status: :open,
    occurred_at: ~U[2024-03-07 08:58:00Z],
    departure_country: "Libya",
    departed_at: ~U[2024-03-07 08:58:00Z],
    sar_zone: :sar1,
    phone_number: "some phone_number",
    authorities_details: "some authorities_details",
    boat_type: :rubber,
    boat_notes: "some boat_notes",
    boat_number_of_engines: 42,
    pob_total: 42,
    pob_men: 42,
    pob_women: 42,
    pob_minors: 42,
    pob_gender_ambiguous: 42,
    pob_medical_cases: 42,
    people_dead: 42,
    people_missing: 42,
    outcome: :unknown,
    arrived_at: ~U[2024-03-07 08:58:00Z],
    followup_needed: true,
    urls: "some urls"
  }
  @update_attrs %{
    name: "DC1001-2002",
    notes: "some updated notes",
    status: :ready_for_documentation,
    occurred_at: ~U[2024-03-08 08:58:00Z],
    departure_country: "Syria",
    departed_at: ~U[2024-03-08 08:58:00Z],
    sar_zone: :sar2,
    phone_number: "some updated phone_number",
    authorities_details: "some updated authorities_details",
    boat_type: :wood,
    boat_notes: "some updated boat_notes",
    boat_number_of_engines: 43,
    pob_total: 43,
    pob_men: 43,
    pob_women: 43,
    pob_minors: 43,
    pob_gender_ambiguous: 43,
    pob_medical_cases: 43,
    people_dead: 43,
    people_missing: 43,
    outcome: :interception_ly,
    arrived_at: ~U[2024-03-08 08:58:00Z],
    followup_needed: false,
    urls: "some updated urls"
  }

  @invalid_attrs %{
    name: nil
  }

  # @invalid_name %{
  #   name: "DC100 AC2300"
  # }

  @invalid_status %{
    status: :random
  }

  defp create_case(_) do
    case = case_fixture()
    %{caseStruct: case}
  end

  defp remove_year_from_name(name) do
    String.replace(name, ~r/-\d{4}$/, "")
  end

  defp html_index!(html, text) do
    case :binary.match(html, text) do
      {index, _length} -> index
      :nomatch -> flunk("expected to find #{inspect(text)} in HTML")
    end
  end

  describe "Anonymous user" do
    test "cannot list cases", %{conn: conn} do
      {:error, _} = live(conn, ~p"/cases")
    end
  end

  describe "Readonly user" do
    setup [:create_case, :login_readonly]

    test "can list all cases", %{conn: conn, caseStruct: case} do
      {:ok, _index_live, html} = live(conn, ~p"/cases")

      assert html =~ "Listing Cases"
      assert html =~ remove_year_from_name(case.name)
    end

    test "cannot saves new case", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/cases")

      refute has_element?(index_live, "a", "New Case")
    end

    test "cannot delete case in listing", %{conn: conn, caseStruct: case} do
      {:ok, index_live, _html} = live(conn, ~p"/cases")

      refute has_element?(index_live, "#cases-#{case.id} a", "Delete")
    end
  end

  describe "Index" do
    setup [:create_case, :login_admin]

    test "lists all cases", %{conn: conn, caseStruct: case} do
      {:ok, _index_live, html} = live(conn, ~p"/cases")

      assert html =~ "Listing Cases"
      assert html =~ remove_year_from_name(case.name)
    end

    test "saves new case", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/cases")

      assert index_live |> element("a", "New Case") |> render_click() =~
               "New Case"

      assert_patch(index_live, ~p"/cases/new")

      assert index_live
             |> form("#case-form", case: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert {:ok, _show_live, html} =
               index_live
               |> form("#case-form", case: @create_attrs)
               |> render_submit()
               |> follow_redirect(conn)

      assert html =~ "Case created successfully"
      assert html =~ "some notes"
    end

    test "updates case in listing", %{conn: conn, caseStruct: case} do
      {:ok, index_live, _html} = live(conn, ~p"/cases")

      assert index_live |> element("#cases-#{case.id} a", "Edit") |> render_click() =~
               "Edit Case"

      assert_patch(index_live, ~p"/cases/#{case}/edit")

      assert index_live
             |> form("#case-form", case: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert_raise ArgumentError, fn ->
        index_live
        |> form("#case-form", case: @invalid_status)
        |> render_change() =~ "must be one of"
      end

      assert {:ok, _view, html} =
               index_live
               |> form("#case-form", case: @update_attrs)
               |> render_submit()
               |> follow_redirect(conn, ~p"/cases")

      assert html =~ "Case updated successfully"
      assert html =~ "some updated notes"
    end

    test "deletes case in listing", %{conn: conn, caseStruct: case} do
      {:ok, index_live, _html} = live(conn, ~p"/cases")

      assert index_live |> element("#cases-#{case.id} a", "Delete") |> render_click()
      # TODO: Needs to accomodate new date grouping
      # assert has_element?(index_live, "#cases-#{case.id}", "display")
    end
  end

  describe "Index defaults" do
    setup [:login_admin]

    test "lists cases by occurred_at descending on initial load", %{conn: conn} do
      oldest = case_fixture(%{name: "DC9001-2024", occurred_at: ~U[2024-03-01 10:00:00Z]})
      middle = case_fixture(%{name: "DC9002-2024", occurred_at: ~U[2024-03-02 10:00:00Z]})
      newest = case_fixture(%{name: "DC9003-2024", occurred_at: ~U[2024-03-03 10:00:00Z]})

      {:ok, _index_live, html} = live(conn, ~p"/cases")

      oldest_name = remove_year_from_name(oldest.name)
      middle_name = remove_year_from_name(middle.name)
      newest_name = remove_year_from_name(newest.name)

      assert html_index!(html, newest_name) < html_index!(html, middle_name)
      assert html_index!(html, middle_name) < html_index!(html, oldest_name)
    end

    test "does not include queued cases on initial load", %{conn: conn} do
      listed_case = case_fixture(%{name: "DC9010-2024", status: :open})
      queued_case = case_fixture(%{name: "DC9011-2024", status: :queued})

      {:ok, _index_live, html} = live(conn, ~p"/cases")

      assert html =~ remove_year_from_name(listed_case.name)
      refute html =~ remove_year_from_name(queued_case.name)
    end
  end

  describe "Index filters" do
    setup [:login_admin]

    test "changing occurred_at filter updates the listed cases", %{conn: conn} do
      older_case = case_fixture(%{name: "DC9101-2024", occurred_at: ~U[2024-03-01 10:00:00Z]})
      middle_case = case_fixture(%{name: "DC9102-2024", occurred_at: ~U[2024-03-10 10:00:00Z]})
      newest_case = case_fixture(%{name: "DC9103-2024", occurred_at: ~U[2024-03-20 10:00:00Z]})

      initial_params = %{
        "filters" => %{
          "0" => %{"field" => "occurred_at_day", "op" => ">=", "value" => "2024-03-10"}
        }
      }

      {:ok, index_live, _html} = live(conn, ~p"/cases?#{initial_params}")

      assert has_element?(
               index_live,
               "#user-filter-form input[name='filters[2][value]'][value='2024-03-10']"
             )

      html = render(index_live)
      refute html =~ remove_year_from_name(older_case.name)
      assert html =~ remove_year_from_name(middle_case.name)
      assert html =~ remove_year_from_name(newest_case.name)

      updated_params = %{
        "filters" => %{
          "2" => %{"value" => "2024-03-20"}
        }
      }

      index_live
      |> element("#user-filter-form")
      |> render_change(updated_params)

      patch = assert_patch(index_live)
      assert patch =~ "filters[2][value]=2024-03-20"
      refute patch =~ "filters[2][value]=2024-03-10"

      assert has_element?(
               index_live,
               "#user-filter-form input[name='filters[2][value]'][value='2024-03-20']"
             )

      html = render(index_live)
      refute html =~ remove_year_from_name(older_case.name)
      refute html =~ remove_year_from_name(middle_case.name)
      assert html =~ remove_year_from_name(newest_case.name)
    end
  end

  describe "Show" do
    setup [:create_case, :login_admin]

    test "shows only configured fragments for the selected event type", %{
      conn: conn,
      caseStruct: case
    } do
      previous = Application.get_env(:case_manager, :event_fragments)

      on_exit(fn ->
        if previous,
          do: Application.put_env(:case_manager, :event_fragments, previous),
          else: Application.delete_env(:case_manager, :event_fragments)
      end)

      Application.put_env(:case_manager, :event_fragments, %{
        "log_entry" => ["Responder did not speak English"],
        "phone_call" => ["Call dropped"]
      })

      {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")
      assert has_element?(show_live, "#fragment-event_form_small_textarea-0")

      assert has_element?(
               show_live,
               "#event-form section > div > #fragments-event_form_small_textarea #fragment-event_form_small_textarea-0.text-xs"
             )

      refute has_element?(show_live, "#fragment-phone-call-notes-0")

      show_live
      |> element("#event_type_phone_call")
      |> render_change(%{"event" => %{"type" => "phone_call"}})

      assert has_element?(show_live, "#fragment-phone-call-notes-0")

      assert has_element?(
               show_live,
               "#phone-call-fields > #fragments-phone-call-notes #fragment-phone-call-notes-0.text-xs"
             )

      refute has_element?(show_live, "#fragment-event_form_small_textarea-0")

      show_live
      |> element("#event_type_log_entry")
      |> render_change(%{"event" => %{"type" => "log_entry"}})

      assert has_element?(show_live, "#fragment-event_form_small_textarea-0")
      refute has_element?(show_live, "#fragment-phone-call-notes-0")
    end

    test "displays case", %{conn: conn, caseStruct: case} do
      {:ok, _show_live, html} = live(conn, ~p"/cases/#{case}")

      assert html =~ "Show Case"
      assert html =~ remove_year_from_name(case.name)
    end

    test "edit button leads to correct URL", %{conn: conn, caseStruct: case} do
      {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

      assert show_live |> element("a", "Edit") |> render_click() =~
               "Edit case"

      assert_patch(show_live, ~p"/cases/#{case}/show/edit")
    end

    test "adds an event through small form", %{conn: conn, caseStruct: case} do
      {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

      refute has_element?(show_live, "#assoc_events .card")

      assert show_live
             |> form("#event-form", event: %{body: "Test event body"})
             |> render_submit()

      [event] = Events.list_events_for_case(case.id)

      assert has_element?(show_live, "##{event.id}-card")

      html = render(show_live)
      assert html =~ "Log entry created successfully"
      assert html =~ "Test event body"
    end

    test "adds a phone call with unvalidated metadata", %{conn: conn, caseStruct: case} do
      {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

      show_live
      |> form("#event-form", event: %{type: "phone_call"})
      |> render_change()

      show_live
      |> form("#event-form", event: %{metadata: %{direction: "incoming"}})
      |> render_change()

      assert has_element?(show_live, "#phone-call-number")
      assert has_element?(show_live, "#phone-call-direction")
      assert has_element?(show_live, "#phone-call-direction-incoming[type=radio][checked]")
      assert has_element?(show_live, "#phone-call-direction-outgoing[type=radio]")
      assert has_element?(show_live, "#phone-call-direction-no-answer[type=radio]")
      assert has_element?(show_live, "#phone-call-timestamp")
      assert has_element?(show_live, "#phone-call-notes")

      show_live
      |> form("#event-form",
        event: %{
          type: "phone_call",
          metadata: %{
            number: "+34 600 123 456",
            direction: "incoming",
            timestamp: "2026-11-02T14:30",
            notes: "Caller requested assistance"
          }
        }
      )
      |> render_submit()

      [event] = Events.list_events_for_case(case.id)

      assert event.type == "phone_call"
      assert event.body == "Caller requested assistance"

      assert event.metadata == %{
               "number" => "+34 600 123 456",
               "direction" => "incoming",
               "timestamp" => "2026-11-02T14:30",
               "notes" => "Caller requested assistance"
             }

      assert has_element?(show_live, "##{event.id}-card")
      assert render(show_live) =~ "Phone call created successfully"
    end

    test "adds a phone call with no answer", %{conn: conn, caseStruct: case} do
      {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

      show_live
      |> form("#event-form", event: %{type: "phone_call"})
      |> render_change()

      show_live
      |> form("#event-form", event: %{type: "phone_call", metadata: %{direction: "no_answer"}})
      |> render_submit()

      [event] = Events.list_events_for_case(case.id)
      assert event.metadata["direction"] == "no_answer"
      assert has_element?(show_live, "##{event.id}-card .hero-phone-x-mark")
    end

    test "switches comment types inside the message pane", %{conn: conn, caseStruct: case} do
      {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

      assert has_element?(show_live, "[data-dual-pane-layout]")
      assert has_element?(show_live, "#right-column #event_form_small_textarea")

      show_live
      |> form("#event-form", event: %{type: "phone_call"})
      |> render_change()

      assert has_element?(show_live, "#right-column #event-form")
      refute has_element?(show_live, "#right-column #event_form_small_textarea")

      show_live
      |> form("#event-form", event: %{type: "log_entry"})
      |> render_change()

      assert has_element?(show_live, "#right-column #event_form_small_textarea")
      assert has_element?(show_live, "#left-column")
    end

    test "allows a phone call without metadata", %{conn: conn, caseStruct: case} do
      {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

      show_live
      |> form("#event-form", event: %{type: "phone_call"})
      |> render_change()

      show_live
      |> form("#event-form", event: %{type: "phone_call"})
      |> render_submit()

      [event] = Events.list_events_for_case(case.id)
      assert event.type == "phone_call"
      assert event.body == "Phone call"
    end

    test "updates case content after external edit", %{conn: conn, caseStruct: case} do
      {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

      # Initial assertion
      html = render(show_live)
      assert html =~ remove_year_from_name(case.name)
      assert html =~ case.notes

      # Update the case externally
      updated_attrs = %{name: "DC1000-2002", notes: "Updated case notes"}
      {:ok, _} = CaseManager.Cases.update_case(case, updated_attrs)

      # Check that the page now has the updated content
      updated_html = render(show_live)
      assert updated_html =~ updated_attrs.name
      assert updated_html =~ updated_attrs.notes
      refute updated_html =~ remove_year_from_name(case.name)
      refute updated_html =~ case.notes
    end

    test "doesn't update case content if external edit to different case", %{
      conn: conn,
      caseStruct: case
    } do
      {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

      # Initial assertion
      html = render(show_live)
      assert html =~ remove_year_from_name(case.name)
      assert html =~ case.notes

      # Create and update a different case
      different_case = case_fixture()
      updated_attrs = %{name: "DC2000-2003", notes: "Different case notes"}
      {:ok, _} = CaseManager.Cases.update_case(different_case, updated_attrs)

      # Check that the page still has the original content
      updated_html = render(show_live)
      assert updated_html =~ remove_year_from_name(case.name)
      assert updated_html =~ case.notes
      refute updated_html =~ updated_attrs.name
      refute updated_html =~ updated_attrs.notes
    end

    test "updates events after external addition", %{conn: conn, caseStruct: case} do
      {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

      # Initial assertion
      html = render(show_live)
      refute html =~ "External event 1"
      refute html =~ "External event 2"
      refute html =~ "Event for different case"

      # Add events externally
      CaseManager.Events.create_event(%{cases: [case.id], body: "External event 1"})
      CaseManager.Events.create_event(%{cases: [case.id], body: "External event 2"})

      # Create a second case and add an event to it
      second_case = case_fixture()

      CaseManager.Events.create_event(%{
        cases: [second_case.id],
        body: "Event for different case"
      })

      # Check that the page now has the new events for the current case, but not the event for the second case
      updated_html = render(show_live)
      assert updated_html =~ "External event 1"
      assert updated_html =~ "External event 2"
      refute updated_html =~ "Event for different case"
    end

    test "updates associated event and reflects change", %{conn: conn, caseStruct: case} do
      {:ok, show_live, _html} = live(conn, ~p"/cases/#{case}")

      # Create an associated event
      {:ok, event} =
        CaseManager.Events.create_event(%{cases: [case.id], body: "Initial event body"})

      # Initial assertion
      html = render(show_live)
      assert html =~ "Initial event body"

      # Update the event externally
      CaseManager.Events.update_event(event, %{body: "Updated event body"})

      # Check that the page now has the updated event content
      updated_html = render(show_live)
      assert updated_html =~ "Updated event body"
      refute updated_html =~ "Initial event body"
    end
  end

  describe "Edit" do
    setup [:create_case, :login]

    test "updates case on edit screen", %{conn: conn, caseStruct: case} do
      {:ok, edit_live, _html} = live(conn, ~p"/cases/#{case}/show/edit")

      assert edit_live
             |> form("#case-form", case: @invalid_attrs)
             |> render_change() =~ "can&#39;t be blank"

      assert {:ok, _view, html} =
               edit_live
               |> form("#case-form", case: @update_attrs)
               |> render_submit()
               |> follow_redirect(conn, ~p"/cases/#{case}")

      assert html =~ "Case updated successfully"
      assert html =~ "some updated notes"
    end

    test "renders compact map on edit screen", %{conn: conn, caseStruct: case} do
      {:ok, edit_live, _html} = live(conn, ~p"/cases/#{case}/show/edit")

      assert has_element?(edit_live, "#case-form #case-map[data-zoom-to-cases='true']")
      refute has_element?(edit_live, "#right-column #case-map")
      refute has_element?(edit_live, "h1", "Position Preview")
    end

    test "previews unsaved position changes on the edit map", %{
      conn: conn,
      caseStruct: case
    } do
      {:ok, edit_live, _html} = live(conn, ~p"/cases/#{case}/show/edit")

      edit_live
      |> element("#case-form")
      |> render_change(%{"case" => %{"positions_sort" => ["new"]}})

      case_id = case.id

      assert_push_event edit_live, "case_update", %{
        case_positions: [%{id: ^case_id, positions: []}]
      }

      edit_live
      |> element("#case-form")
      |> render_change(%{
        "case" => %{
          "positions_sort" => ["0"],
          "positions" => %{
            "0" => %{
              "short_code" => "35 01 / 012 05",
              "timestamp" => "2023-01-01T10:00"
            }
          }
        }
      })

      case_name = case.name
      timestamp = DateTime.to_unix(~U[2023-01-01 10:00:00Z])

      assert_push_event edit_live, "case_update", %{
        case_positions: [
          %{
            id: ^case_id,
            name: ^case_name,
            type: :case,
            positions: [[^timestamp, lat, lon]]
          }
        ]
      }

      assert_in_delta lat, 35.016666666666666, 0.000001
      assert_in_delta lon, 12.083333333333334, 0.000001
    end

    test "imported-from is set but never overwritten", %{conn: conn} do
      {:ok, index_live, _html} = live(conn, ~p"/cases/new")

      assert {:ok, _show_live, html} =
               index_live
               |> form("#case-form", case: @create_attrs)
               |> render_submit()
               |> follow_redirect(conn)

      assert html =~ "Case created successfully"
      assert html =~ "cm-form"

      {:ok, manual_case} =
        CaseManager.Cases.create_case(
          Map.merge(@create_attrs, %{
            name: "DC9999-2020",
            imported_from: "manual_import"
          })
        )

      {:ok, edit_live, _html} = live(conn, ~p"/cases/#{manual_case}/show/edit")

      assert {:ok, _show_live, html} =
               edit_live
               |> form("#case-form", case: %{notes: "Updated notes"})
               |> render_submit()
               |> follow_redirect(conn, ~p"/cases/#{manual_case}")

      assert html =~ "Case updated successfully"
      assert Cases.get_case!(manual_case.id).imported_from == "manual_import"
    end

    test "refreshes edit form after external update", %{conn: conn, caseStruct: case} do
      {:ok, edit_live, _html} = live(conn, ~p"/cases/#{case}/show/edit")

      # Initial assertion
      assert edit_live |> form("#case-form") |> render() =~ case.notes

      # Edit another field without submitting
      assert edit_live
             |> form("#case-form", case: %{name: "Updated Title"})
             |> render_change() =~ "Updated Title"

      # Update case externally
      CaseManager.Cases.update_case(case, %{notes: "Externally updated notes"})

      # Check that the form has been refreshed with the new data
      updated_form = edit_live |> form("#case-form") |> render()
      assert updated_form =~ "Externally updated notes"
      refute updated_form =~ case.notes

      # Check that the form still has the updated title
      assert updated_form =~ "Updated Title"
    end

    test "doesn't refresh edit when a different case was edited", %{conn: conn, caseStruct: case} do
      {:ok, edit_live, _html} = live(conn, ~p"/cases/#{case}/show/edit")

      # Initial assertion
      assert edit_live |> form("#case-form") |> render() =~ case.notes

      # Create and update a different case
      {:ok, different_case} =
        CaseManager.Cases.create_case(%{
          notes: "Different case notes",
          name: "DC2000-2003",
          status: :open,
          occurred_at: ~U[2023-01-01 10:00:00Z]
        })

      CaseManager.Cases.update_case(different_case, %{notes: "Updated different case notes"})

      # Check that the form hasn't been refreshed
      updated_form = edit_live |> form("#case-form") |> render()
      assert updated_form =~ case.notes
      refute updated_form =~ "Updated different case notes"
    end
  end

  describe "Authorization" do
    setup [:create_case]

    test "ops user cannot delete case via event", %{conn: conn, caseStruct: caseStruct} do
      %{conn: conn} = login_ops(%{conn: conn})
      {:ok, index_live, _html} = live(conn, ~p"/cases")

      # Button should be hidden (using Permit in CaseCardComponent)
      refute has_element?(index_live, "#cases-cases-#{caseStruct.id} a", "Delete Case")

      # Direct event should result in a redirect by the AuthorizeHook
      assert render_click(index_live, "delete", %{"id" => caseStruct.id}) =~
               "You do not have permission to perform this action."

      {:ok, edit_live, _html} = live(conn, ~p"/cases/#{caseStruct}/show/edit")
      refute has_element?(edit_live, "button", "Delete Case")

      assert Cases.get_case!(caseStruct.id)
    end

    test "documentation user CAN delete case", %{conn: conn, caseStruct: caseStruct} do
      %{conn: conn} = login_docs(%{conn: conn})
      {:ok, index_live, _html} = live(conn, ~p"/cases")

      assert has_element?(index_live, "#cases-#{caseStruct.id}")

      # Click it. We need to find the link inside the card.
      index_live |> element("#cases-#{caseStruct.id} a", "Delete Case") |> render_click()

      # Case should be deleted
      assert_raise Ecto.NoResultsError, fn -> Cases.get_case!(caseStruct.id) end
    end

    @tag capture_log: true
    test "readonly user cannot edit even with shortcut", %{conn: conn, caseStruct: caseStruct} do
      %{conn: conn} = login_readonly(%{conn: conn})
      {:ok, show_live, _html} = live(conn, ~p"/cases/#{caseStruct}")

      # keyup "e" should NOT navigate if unauthorized
      render_keyup(show_live, "key", %{"key" => "e"})

      # Verify we are still on the same page
      assert render(show_live) =~ caseStruct.name
    end

    test "user role can create but not delete", %{conn: conn, caseStruct: caseStruct} do
      # default role :user
      %{conn: conn} = login(%{conn: conn})
      {:ok, index_live, _html} = live(conn, ~p"/cases")

      assert has_element?(index_live, "a", "Open New Case")
      refute has_element?(index_live, "#cases-#{caseStruct.id} a", "Delete Case")

      assert render_click(index_live, "delete", %{"id" => caseStruct.id}) =~
               "You do not have permission to perform this action."

      assert Cases.get_case!(caseStruct.id)
    end

    test "commenter role can read but not edit", %{conn: conn, caseStruct: caseStruct} do
      %{conn: conn} = login_commenter(%{conn: conn})
      {:ok, show_live, html} = live(conn, ~p"/cases/#{caseStruct}")

      assert html =~ caseStruct.name
      refute has_element?(show_live, "a", "Edit case")

      # Try to access edit page directly
      assert {:error, {:live_redirect, %{to: "/", flash: _flash}}} =
               live(conn, ~p"/cases/#{caseStruct}/show/edit")
    end

    test "ops role can edit", %{conn: conn, caseStruct: caseStruct} do
      %{conn: conn} = login_ops(%{conn: conn})
      {:ok, show_live, _html} = live(conn, ~p"/cases/#{caseStruct}")

      assert has_element?(show_live, "a", "Edit case")

      {:ok, edit_live, _html} = live(conn, ~p"/cases/#{caseStruct}/show/edit")

      assert edit_live
             |> form("#case-form", case: %{notes: "Ops updated notes"})
             |> render_submit()
             |> follow_redirect(conn, ~p"/cases/#{caseStruct}")

      assert Cases.get_case!(caseStruct.id).notes == "Ops updated notes"
    end

    test "map_only role is blocked from cases", %{conn: conn, caseStruct: caseStruct} do
      %{conn: conn} = login_map_only(%{conn: conn})

      # Should be redirected by require_regular_user plug
      conn = get(conn, ~p"/cases")
      assert redirected_to(conn) == ~p"/users/log-in"
      assert Phoenix.Flash.get(conn.assigns.flash, :error) =~ "permission"

      conn = get(conn, ~p"/cases/#{caseStruct}")
      assert redirected_to(conn) == ~p"/users/log-in"
    end

    test "map_only role is blocked from cases via LiveView mount", %{
      conn: conn,
      caseStruct: caseStruct
    } do
      %{conn: conn} = login_map_only(%{conn: conn})

      {:error, {:redirect, %{to: "/users/log-in"}}} = live(conn, ~p"/cases")

      {:error, {:redirect, %{to: "/users/log-in"}}} = live(conn, ~p"/cases/#{caseStruct}")

      {:error, {:redirect, %{to: "/users/log-in"}}} =
        live(conn, ~p"/cases/#{caseStruct}/show/edit")
    end
  end
end
