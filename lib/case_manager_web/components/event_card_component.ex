defmodule CaseManagerWeb.EventCardComponent do
  use CaseManagerWeb, :html

  import CaseManagerWeb.DynamicEventComponent
  alias CaseManager.EventTypes

  attr :event, :map, required: true
  attr :display_time, :boolean, default: false
  attr :navigate_to, :any, default: nil
  slot :actions

  def event_card(assigns) do
    image_attachments = image_attachments(assigns.event)

    assigns =
      assigns
      |> assign(:image_attachments, image_attachments)
      |> assign(:lightbox_id, "attachment-lightbox-#{assigns.event.id}")
      |> assign(:lightbox_items, lightbox_items(image_attachments))
      |> assign(:body_module, EventTypes.body(assigns.event.type))

    ~H"""
    <.card id={"#{@event.id}-card"}>
      <:icon>
        <%= if show_user_avatar?(@event) do %>
          <div
            class="flex h-6 w-6 shrink-0 items-center justify-center rounded-full text-xs font-semibold text-white"
            style={"background-color: #{@event |> event_user() |> user_color()}"}
          >
            {@event |> event_user() |> avatar_letter()}
          </div>
        <% else %>
          <.icon name={EventTypes.icon(@event)} class="h-4 w-4" />
        <% end %>
      </:icon>
      <:title>
        <div class="flex items-center gap-2">
          <%= if @navigate_to do %>
            <a href={@navigate_to} class="">
              {EventTypes.title(@event)}
            </a>
          <% else %>
            {EventTypes.title(@event)}
          <% end %>
        </div>
      </:title>
      <:tag>
        <.tag_badge small={true} color={EventTypes.color(@event.type)}>
          {@event.type}
        </.tag_badge>
      </:tag>
      <:timestamp>
        <.timestamp display_time={@display_time} timestamp={@event.received_at} />
      </:timestamp>
      <:actions :if={@actions != []}>
        {render_slot(@actions)}
      </:actions>
      <section :for={attachment <- event_attachments(@event)} class="mb-2">
        <.attachment
          attachment={attachment}
          lightbox_group={if attachment_image?(attachment), do: @lightbox_id}
          lightbox_index={
            if attachment_image?(attachment),
              do: image_attachment_index(@image_attachments, attachment)
          }
        />
      </section>
      <.lightbox id={@lightbox_id} items={@lightbox_items} />
      <.dynamic_event module={@body_module} function={:body} event={@event} />
    </.card>
    """
  end

  defp event_user(event), do: Map.get(event, :user)

  defp event_attachments(event) do
    case Map.get(event, :attachments, []) do
      %Ecto.Association.NotLoaded{} -> []
      attachments -> attachments
    end
  end

  defp image_attachments(event) do
    event
    |> event_attachments()
    |> Enum.filter(&attachment_image?/1)
  end

  defp image_attachment_index(image_attachments, attachment) do
    Enum.find_index(image_attachments, &(&1.id == attachment.id)) || 0
  end

  defp lightbox_items(image_attachments) do
    Enum.map(image_attachments, fn attachment ->
      %{
        id: attachment.id,
        url: ~p"/attachments/#{attachment.id}/file",
        label: CaseManagerWeb.ExtendedComponents.attachment_name(attachment)
      }
    end)
  end

  defp attachment_image?(attachment), do: CaseManager.Uploads.image_attachment?(attachment)

  defp show_user_avatar?(event) do
    EventTypes.avatar?(event.type) and
      case event_user(event) do
        %{name: name} when is_binary(name) -> String.trim(name) != ""
        _user -> false
      end
  end

  defp avatar_letter(%{name: name}) when is_binary(name) do
    name
    |> String.trim()
    |> String.first()
  end

  defp avatar_letter(_user), do: nil

  defp user_color(%{color: color}) when is_binary(color) and color != "", do: color
  defp user_color(_user), do: "#6B7280"
end
