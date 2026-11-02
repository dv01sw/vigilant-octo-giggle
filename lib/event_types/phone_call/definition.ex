defmodule CaseManager.EventTypes.PhoneCall do
  alias CaseManager.EventTypes.PhoneCall.{Body, Form}

  def type, do: "phone_call"

  def definition do
    %{
      icon: {Body, :icon},
      label: "Phone Call",
      composer_order: 2,
      body: Body,
      title: {Body, :title},
      prepare_params: {Form, :prepare_params},
      success_message: "Phone call created successfully",
      create_form: {Form, :create_fields},
      edit_form: {Form, :edit_fields},
      avatar?: false
    }
  end
end
