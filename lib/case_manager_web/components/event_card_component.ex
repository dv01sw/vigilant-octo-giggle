defmodule CaseManagerWeb.EventCardComponent do
  use CaseManagerWeb, :html

  alias CaseManager.FetchSupervisor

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
          <.icon name={FetchSupervisor.get_icon_for(@event.type)} class="h-4 w-4" />
        <% end %>
      </:icon>
      <:title>
        <div class="flex items-center gap-2">
          <%= if @navigate_to do %>
            <a href={@navigate_to} class="">
              {display_title(@event)}
            </a>
          <% else %>
            {display_title(@event)}
          <% end %>
        </div>
      </:title>
      <:tag>
        <.tag_badge small={true} color={FetchSupervisor.get_color_for(@event.type)}>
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
        <%= if attachment_image?(attachment) do %>
          <div class="space-y-1">
            <a
              href={~p"/attachments/#{attachment.id}/file"}
              data-lightbox-trigger
              data-lightbox-group={@lightbox_id}
              data-lightbox-index={image_attachment_index(@image_attachments, attachment)}
            >
              <img
                src={attachment_variant_url(attachment, "thumb")}
                srcset={
                  [
                    "#{attachment_variant_url(attachment, "thumb")} 320w",
                    "#{attachment_variant_url(attachment, "medium")} 800w",
                    "#{attachment_variant_url(attachment, "large")} 1600w"
                  ]
                  |> Enum.join(", ")
                }
                sizes="(max-width: 768px) 100vw, 800px"
                alt={attachment_name(attachment)}
                class="cursor-zoom-in rounded-md"
              />
            </a>
            <a
              href={~p"/attachments/#{attachment.id}/file"}
              class="block text-xs text-gray-500 underline-offset-2 hover:text-gray-700 hover:underline"
              data-lightbox-filename-source
            >
              {attachment_name(attachment)}
            </a>
          </div>
        <% else %>
          <a href={~p"/attachments/#{attachment.id}/file"} class="text-sm text-blue-600 underline">
            {attachment_name(attachment)}
          </a>
        <% end %>
      </section>
      <.lightbox id={@lightbox_id} items={@lightbox_items} />
      <.render_body event={@event} />
    </.card>
    """
  end

  defp render_body(%{event: %{type: "email"} = event} = assigns) do
    assigns = assign(assigns, :metadata, Map.get(event, :metadata, %{}))

    ~H"""
    <div class="border border-gray-200 dark:border-gray-700 rounded-lg overflow-clip text-sm m-2">
      <div class="bg-gray-700 dark:bg-gray-100/50 p-4 border-b border-gray-200 dark:border-gray-700 space-y-2">
        <span :if={@event.from} class="text-gray-100 dark:text-gray-900 font-bold text-sm">
          {@event.from}
        </span>
        <.email_header_row label="To" value={Map.get(@metadata, "to") |> format_email_addr_list()} />
        <.email_header_row label="CC" value={Map.get(@metadata, "cc") |> format_email_addr_list()} />
        <.email_header_row label="BCC" value={Map.get(@metadata, "bcc") |> format_email_addr_list()} />
        <div :if={Map.get(@metadata, "subject")} class="flex items-start">
          <span class="text-gray-100 dark:text-gray-900 font-bold text-sm">
            {Map.get(@metadata, "subject")}
          </span>
        </div>
      </div>
      <div class="p-4 prose dark:prose-invert max-w-full text-sm">
        <.markdown text={@event.body} />
      </div>
    </div>
    """
  end

  defp render_body(%{event: _event} = assigns) do
    ~H"""
    <.markdown text={@event.body} />
    """
  end

  attr :label, :string, required: true
  attr :value, :any

  defp email_header_row(assigns) do
    ~H"""
    <div :if={@value} class="flex items-center">
      <span class="w-20 shrink-0 font-semibold text-gray-300 dark:text-gray-500">{@label}:</span>
      <span class="text-gray-100 dark:text-gray-900">{@value}</span>
    </div>
    """
  end

  def format_email_addr_list(nil), do: nil

  def format_email_addr_list(list) do
    list
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> shorten_list_to_three()
    |> Enum.join(", ")
  end

  def shorten_list_to_three(list) do
    if Enum.count(list) > 3 do
      Enum.take(list, 3) |> Enum.concat(["..."])
    else
      list
    end
  end

  defp display_title(%{user: %{name: name}, title: title}) when is_binary(name) do
    case String.trim(name) do
      "" -> title
      trimmed_name -> trimmed_name
    end
  end

  defp display_title(event), do: event.title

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
        label: attachment_name(attachment)
      }
    end)
  end

  defp attachment_name(%{original_filename: filename, path: path}) when is_binary(filename) do
    case String.trim(filename) do
      "" -> Path.basename(path)
      trimmed_filename -> trimmed_filename
    end
  end

  defp attachment_name(%{path: path}), do: Path.basename(path)

  defp attachment_image?(attachment), do: CaseManager.Uploads.image_attachment?(attachment)

  defp attachment_variant_url(attachment, variant) do
    ~p"/attachments/#{attachment.id}/file?variant=#{variant}"
  end

  defp show_user_avatar?(event) do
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
