defmodule CaseManager.EventTypes.PhoneCallTest do
  use ExUnit.Case, async: true

  alias CaseManager.EventTypes

  test "phone call form is available in the composer and editor" do
    assert EventTypes.form("phone_call", :edit) ==
             {CaseManager.EventTypes.PhoneCall.Form, :edit_fields}

    assert EventTypes.editable?("phone_call")
    assert "phone_call" in Enum.map(EventTypes.create_options(), &elem(&1, 0))
  end
end
