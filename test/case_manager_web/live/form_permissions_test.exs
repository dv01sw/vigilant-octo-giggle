defmodule CaseManagerWeb.FormPermissionsTest do
  use ExUnit.Case, async: true

  alias CaseManager.Accounts.{Scope, User}

  alias CaseManagerWeb.{
    CaseForm,
    EventLive,
    MailTemplateLive,
    PassengerLive,
    PlaceLive,
    PositionLive,
    TagLive,
    UserLive,
    ZoneLive
  }

  @tag capture_log: true
  test "read-only users cannot save through the form component callbacks" do
    for {component, key, resource} <- [
          {CaseForm, :case, %CaseManager.Cases.Case{}},
          {EventLive.FormComponent, :event, %CaseManager.Events.Event{type: "log_entry"}},
          {MailTemplateLive.FormComponent, :mail_template,
           %CaseManager.MailTemplates.MailTemplate{}},
          {PassengerLive.FormComponent, :passenger, %CaseManager.Passengers.Passenger{}},
          {PlaceLive.FormComponent, :place, %CaseManager.Places.Place{}},
          {PositionLive.FormComponent, :position, %CaseManager.Positions.Position{}},
          {TagLive.FormComponent, :tag, %CaseManager.Tags.Tag{}},
          {UserLive.FormComponent, :user, %User{}},
          {ZoneLive.FormComponent, :zone, %CaseManager.Zones.Zone{}}
        ] do
      assigns = %{
        __changed__: %{},
        current_scope: %Scope{user: %User{role: :readonly, email: "reader@example.org"}},
        action: :new,
        flash: %{}
      }

      socket = %Phoenix.LiveView.Socket{assigns: Map.put(assigns, key, resource)}

      assert {:noreply, denied} =
               component.handle_event("save", %{Atom.to_string(key) => %{}}, socket)

      assert Phoenix.Flash.get(denied.assigns.flash, :error) == "Method not allowed"
    end
  end
end
