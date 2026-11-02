defmodule CaseManager.EventTypes.LogEntryTest do
  use ExUnit.Case, async: true

  alias CaseManager.EventTypes

  test "log entry form is available in the composer and editor" do
    assert EventTypes.form("log_entry", :create) ==
             {CaseManager.EventTypes.LogEntry.Form, :create_fields}

    assert EventTypes.form("log_entry", :new) ==
             {CaseManager.EventTypes.LogEntry.StandaloneForm, :create_fields}

    assert EventTypes.editable?("log_entry")
    assert "log_entry" in Enum.map(EventTypes.create_options(), &elem(&1, 0))
  end
end
