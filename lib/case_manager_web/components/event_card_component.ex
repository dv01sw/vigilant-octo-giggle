defmodule CaseManagerWeb.EventCardComponent do
  use CaseManagerWeb, :html

  alias CaseManager.FetchSupervisor

  attr :event, :map, required: true
  attr :display_time, :boolean, default: false
  attr :navigate_to, :any, default: nil
  slot :actions

  def event_card(assigns) do
    ~H"""
    <.card id={"#{@event.id}-card"}>
      <:icon>
        <.icon name={FetchSupervisor.get_icon_for(@event.type)} class="h-4 w-4" />
      </:icon>
      <:title>
        <%= if @navigate_to do %>
          <a href={@navigate_to} class="">
            {@event.title}
          </a>
        <% else %>
          {@event.title}
        <% end %>
      </:title>
      <:tag>
        <%= if @navigate_to do %>
          <a href={@navigate_to} class="">
            <.tag_badge small={true} color={FetchSupervisor.get_color_for(@event.type)}>
              {@event.type}
            </.tag_badge>
          </a>
        <% else %>
          <.tag_badge small={true} color={FetchSupervisor.get_color_for(@event.type)}>
            {@event.type}
          </.tag_badge>
        <% end %>
      </:tag>
      <:timestamp>
        <.timestamp display_time={@display_time} timestamp={@event.received_at} />
      </:timestamp>
      <:actions :if={@actions != []}>
        {render_slot(@actions)}
      </:actions>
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
        <.email_header_row label="To" value={Map.get(@metadata, "to")} />
        <.email_header_row label="CC" value={Map.get(@metadata, "cc")} />
        <.email_header_row label="BCC" value={Map.get(@metadata, "bcc")} />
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
end
