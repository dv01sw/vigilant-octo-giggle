defmodule CaseManagerWeb.EventLive.PhoneCallForm do
  use CaseManagerWeb, :html

  attr :metadata, :map, required: true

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
          <legend class="label mb-1">Direction</legend>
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
    </div>
    """
  end
end
