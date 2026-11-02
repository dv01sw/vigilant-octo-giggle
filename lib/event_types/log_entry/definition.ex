defmodule CaseManager.EventTypes.LogEntry do
  def type, do: "log_entry"

  def definition do
    %{
      icon: "hero-chat-bubble-left-right",
      label: "Log Entry",
      composer_order: 1,
      create_form: {CaseManager.EventTypes.LogEntry.Form, :create_fields},
      new_form: {CaseManager.EventTypes.LogEntry.StandaloneForm, :create_fields},
      edit_form: {CaseManager.EventTypes.LogEntry.Form, :edit_fields}
    }
  end
end
