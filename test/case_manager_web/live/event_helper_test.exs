defmodule CaseManagerWeb.EventHelperTest do
  use ExUnit.Case, async: true

  alias CaseManager.Accounts.User
  alias CaseManager.Events.Event
  alias CaseManagerWeb.EventHelper

  test "alerts the viewer about incoming emails and other users' log entries" do
    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, flash: %{}}}
    user = %User{id: 2, name: "Other Operator"}
    log_entry = %Event{type: "log_entry", user: user}

    assert EventHelper.send_event_flash(socket, log_entry, 1).assigns.flash["info"] =~ user.name

    assert EventHelper.send_event_flash(socket, %Event{type: "email"}, 1).assigns.flash["info"] =~
             ~r/email/i

    assert EventHelper.send_event_flash(socket, %Event{type: "unknown"}, 1) == socket
  end

  test "increments an existing associated event count" do
    socket = %Phoenix.LiveView.Socket{assigns: %{__changed__: %{}, assoc_events_counts: 2}}
    assert EventHelper.increase_event_count(socket).assigns.assoc_events_counts == 3
  end
end
