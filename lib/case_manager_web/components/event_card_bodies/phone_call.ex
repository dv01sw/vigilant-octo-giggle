defmodule CaseManagerWeb.EventCardBodies.PhoneCall do
  use CaseManagerWeb, :html

  attr :event, :map, required: true

  def body(assigns) do
    event = assigns.event
    metadata = Map.get(event, :metadata) || %{}

    table_data =
      [
        {"User", phone_call_user(Map.get(event, :user))},
        {"Number", present_value(Map.get(metadata, "number"))},
        {"Call type", direction(Map.get(metadata, "direction"))},
        {"Timestamp", present_value(Map.get(metadata, "timestamp"))}
      ]
      |> Enum.reject(fn {_key, value} -> is_nil(value) end)
      |> Enum.map(fn {key, value} -> %{key: key, value: value} end)

    assigns =
      assigns
      |> assign(:table_data, table_data)
      |> assign(:table_id, "phone_call_#{event.id}")
      |> assign(:notes, present_value(Map.get(metadata, "notes")) || phone_call_body(event.body))

    ~H"""
    <div id={"phone-call-#{@event.id}"}>
      <.compact_table :if={@table_data != []} rows={@table_data} id={@table_id}>
        <:col :let={row}>{row.key}</:col>
        <:col :let={row}>{row.value}</:col>
      </.compact_table>
      <div :if={@notes} id={"phone-call-notes-#{@event.id}"} class="mt-3">
        <.markdown text={@notes} />
      </div>
    </div>
    """
  end

  def title(event) do
    metadata = Map.get(event, :metadata) || %{}

    case direction(Map.get(metadata, "direction")) do
      nil -> "Phone call"
      "No Answer" -> "No answer"
      value -> "#{value} phone call"
    end
  end

  def icon(%{metadata: %{"direction" => "incoming"}}), do: "hero-phone-arrow-down-left"
  def icon(%{metadata: %{"direction" => "outgoing"}}), do: "hero-phone-arrow-up-right"
  def icon(%{metadata: %{"direction" => "no_answer"}}), do: "hero-phone-x-mark"
  def icon(_event), do: "hero-phone"

  defp phone_call_user(%Ecto.Association.NotLoaded{}), do: nil

  defp phone_call_user(user) when is_map(user) do
    present_value(Map.get(user, :name)) || present_value(Map.get(user, :email))
  end

  defp phone_call_user(_user), do: nil

  defp direction("incoming"), do: "Incoming"
  defp direction("outgoing"), do: "Outgoing"
  defp direction("no_answer"), do: "No Answer"
  defp direction(_direction), do: nil

  defp present_value(value) when is_binary(value) do
    if String.trim(value) == "", do: nil, else: value
  end

  defp present_value(_value), do: nil
  defp phone_call_body("Phone call"), do: nil
  defp phone_call_body(body), do: present_value(body)
end
