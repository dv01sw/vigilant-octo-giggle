defmodule CaseManagerWeb.Components.CaseCardComponent do
  use CaseManagerWeb, :live_component

  alias CaseManager.Cases
  alias CaseManager.Cases.Case
  alias Phoenix.LiveView.JS

  attr :size, :atom, default: :small, doc: "The size of the card, :small or :large"
  attr :show_title_link, :boolean, default: true

  def render(assigns) do
    ~H"""
    <div id={@id} data-date={get_date_string(@case)}>
      <.card id={"inner-card-" <> @id }>
        <:icon>
          <.status_icon status={@case.status} class="w-4 h-4" />
        </:icon>
        <:title>
          <.link :if={@show_title_link} patch={~p"/cases/#{@case}"} class="">
            {Cases.get_pretty_names(@case)}
          </.link>
          <span :if={!@show_title_link}>{Cases.get_pretty_names(@case)}</span>
        </:title>
        <:tag>
          <%= if @size == :large do %>
            <%= if resolved_sar_zone(@case) do %>
              <.tag_badge small={true} color={:blue}>
                {resolved_sar_zone(@case)}
              </.tag_badge>
            <% end %>
            <%= for tag <- @case.tags do %>
              <.tag_badge small={true} color={tag.color}>{tag.name}</.tag_badge>
            <% end %>
          <% else %>
            <%= if Cases.get_pretty_status(@case) do %>
              <.tag_badge small={true} color={get_color_for_status(@case.status)}>
                {Cases.get_pretty_status(@case)}
              </.tag_badge>
            <% end %>
          <% end %>
        </:tag>
        <:timestamp>
          <.timestamp timestamp={@case.occurred_at || @case.created_at} />
        </:timestamp>
        <:actions>
          <.link :if={can(@current_scope.user) |> update?(Case)} patch={~p"/cases/#{@case}/edit"}>
            {gettext("Edit Case")}
          </.link>
          <.link
            :if={can(@current_scope.user) |> delete?(Case)}
            class="block"
            phx-click={JS.push("delete", value: %{id: @case.id}) |> hide("##{@id}")}
            data-confirm="Are you sure? This will delete the case including all positions"
          >
            {gettext("Delete Case")}
          </.link>
        </:actions>
        <%= if @size == :large do %>
          <% details = get_details(@case)
          lkp = get_lkp(@case) %>
          <div class="mt-2 space-y-0.5 text-sm text-zinc-600 dark:text-zinc-400">
            <div class="min-h-[1.25rem]">
              <%= if details != [] do %>
                <div class="flex flex-wrap items-center gap-x-1.5">
                  <%= for {{label, value}, index} <- Enum.with_index(details) do %>
                    <span class="flex items-center gap-x-1">
                      <span :if={index > 0} class="text-zinc-400">|</span>
                      <strong class="font-semibold">{label}:</strong>
                      <span>{value}</span>
                    </span>
                  <% end %>
                </div>
              <% end %>
            </div>
            <div class="min-h-[1.25rem]">
              <%= if lkp do %>
                <span class="flex items-center gap-x-1">
                  <strong class="font-semibold">LKP:</strong>
                  <span>{lkp.short_code}</span>
                </span>
              <% end %>
            </div>
          </div>
        <% end %>
        <%= if @case.notes != nil do %>
          {String.slice(@case.notes, 0, 400) <>
            if String.length(@case.notes) > 400, do: "...", else: ""}
        <% end %>
      </.card>
    </div>
    """
  end

  def get_details(case) do
    colors =
      (Map.get(case, :boat_colors) || [])
      |> Enum.map_join(", ", &to_string/1)

    boat_details =
      [colors, case.boat_type]
      |> Enum.reject(&is_nil/1)
      |> Enum.map_join(" ", &to_string/1)

    [
      {"POB", case.pob_total},
      {"Boat", if(String.trim(boat_details) == "", do: nil, else: boat_details)}
    ]
    |> Enum.filter(fn {_, val} -> val end)
  end

  defp get_lkp(case) do
    position =
      case case.positions do
        positions when is_list(positions) ->
          positions |> Enum.sort_by(& &1.timestamp) |> List.last()

        _ ->
          Cases.get_lkp_of_case(case)
      end

    CaseManager.Positions.add_shortcode(position)
  end

  defp resolved_sar_zone(case) do
    case.sar_zone || (is_map(case.departure_place) && Map.get(case.departure_place, :sar_zone))
  end

  defp get_color_for_status(status) do
    case status do
      :open -> :emerald
      :closed -> :gray
      :ready_for_documentation -> :blue
      _ -> :blue
    end
  end

  attr :status, :atom, required: true
  attr :class, :string, default: ""

  def status_icon(%{status: status} = assigns) do
    classes =
      case status do
        :open -> "hero-inbox-solid text-"
        :closed -> "hero-lock-closed text-"
        :ready_for_documentation -> "hero-clipboard-document-list text-0"
        :ready_for_review -> "hero-magnifying-glass-circle text-0"
        _ -> "hero-question-mark-circle text-"
      end

    classes = classes <> Atom.to_string(get_color_for_status(status)) <> "-500"

    assigns = assign(assigns, :icon_name, classes)
    ~H"<span class={[@icon_name, @class]} />"
  end

  defp get_date_string(%{occurred_at: nil}), do: "Unknown date"
  defp get_date_string(%{occurred_at: date}), do: Date.to_string(DateTime.to_date(date))
end
