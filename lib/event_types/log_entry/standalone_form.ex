defmodule CaseManager.EventTypes.LogEntry.StandaloneForm do
  use CaseManagerWeb, :html

  attr :form, :any, required: true

  def create_fields(assigns) do
    ~H"""
    <.input field={@form[:received_at]} type="datetime-local" label="Zulu time received" />
    <.input field={@form[:title]} type="text" label="Title" />
    <.input field={@form[:body]} type="textarea" label="Body" />
    <.input
      field={@form[:cases]}
      type="select"
      label="Associated cases"
      multiple
      autocomplete="on"
      options={Enum.map(CaseManager.Cases.list_open_cases(), &{&1.name, &1.id})}
      value={if is_list(@form.data.cases), do: Enum.map(@form.data.cases, & &1.id), else: []}
    />
    """
  end
end
