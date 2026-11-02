defmodule CaseManagerWeb.EventLive.Forms.PhoneCall do
  use CaseManagerWeb, :html
  import CaseManagerWeb.EventFragmentsComponent

  attr :metadata, :map, required: true
  attr :fragments, :list, default: []

  def create_fields(assigns) do
    ~H"""
    <.phone_call_form metadata={@metadata} fragments={@fragments} />
    """
  end

  attr :form, :any, required: true
  attr :metadata, :map, required: true
  attr :fragments, :list, default: []

  def edit_fields(assigns) do
    ~H"""
    <.phone_call_form metadata={@metadata} fragments={@fragments} />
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

  def prepare_params(params) do
    notes = get_in(params, ["metadata", "notes"]) || ""
    Map.put(params, "body", if(String.trim(notes) == "", do: "Phone call", else: notes))
  end

  attr :metadata, :map, required: true
  attr :fragments, :list, default: []

  def phone_call_form(assigns) do
    ~H"""
    <div
      id="phone-call-fields"
      class="flex flex-col justify-between h-full shadow rounded-lg p-3 border border-base-300 hover:bg-base-100 bg-base-200"
    >
      <div class="grid gap-x-4 sm:grid-cols-2">
        <.input
          id="phone-call-number"
          name="event[metadata][number]"
          type="tel"
          label="Number"
          value={Map.get(@metadata, "number")}
          placeholder="Phone number"
        />
        <fieldset id="phone-call-direction" class="fieldset mb-2">
          <legend class="label mb-1">Call type</legend>
          <div class="flex flex-wrap gap-4">
            <.input
              id="phone-call-direction-outgoing"
              name="event[metadata][direction]"
              type="radio"
              label="Outgoing"
              value="outgoing"
              checked={Map.get(@metadata, "direction") == "outgoing"}
            />
            <.input
              id="phone-call-direction-incoming"
              name="event[metadata][direction]"
              type="radio"
              label="Incoming"
              value="incoming"
              checked={Map.get(@metadata, "direction") == "incoming"}
            />
            <.input
              id="phone-call-direction-no-answer"
              name="event[metadata][direction]"
              type="radio"
              label="No Answer"
              value="no_answer"
              checked={Map.get(@metadata, "direction") == "no_answer"}
            />
          </div>
        </fieldset>
      </div>
      <.input
        id="phone-call-timestamp"
        name="event[metadata][timestamp]"
        type="datetime-local"
        label="Timestamp"
        value={Map.get(@metadata, "timestamp")}
      />
      <.input
        id="phone-call-notes"
        name="event[metadata][notes]"
        type="textarea"
        label="Notes"
        value={Map.get(@metadata, "notes")}
        rows="3"
        placeholder="Add notes about the call"
      />
      <.event_fragments fragments={@fragments} target="phone-call-notes" />
    </div>
    """
  end
end
