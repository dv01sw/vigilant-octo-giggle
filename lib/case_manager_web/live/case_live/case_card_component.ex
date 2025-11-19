defmodule CaseManagerWeb.CaseLive.CaseCardComponent do
  use CaseManagerWeb, :live_component

  alias CaseManager.Cases
  alias CaseManager.Cases.Case
  alias Phoenix.LiveView.JS
  import CaseManager.Auth.Authorization

  attr :size, :atom, default: :small, doc: "The size of the card, :small or :large"

  def render(assigns) do
    ~H"""
    <div id={@id}>
      <.card id={"inner-card-" <> @id }>
        <:icon>
          <.status_icon status={@case.status} class="w-4 h-4" />
        </:icon>
        <:title>
          <.link patch={~p"/cases/#{@case}"} class="">
            {Cases.get_pretty_names(@case)}
          </.link>
        </:title>
        <:tag>
          <%= if Cases.get_pretty_status(@case) do %>
            <.tag_badge small={true} color={get_color_for_status(@case.status)}>
              {Cases.get_pretty_status(@case)}
            </.tag_badge>
          <% end %>
          <%= if Cases.get_year(@case) do %>
            <.tag_badge small={true} color={get_color_for_year_tag(@case)}>
              {Cases.get_year(@case)}
            </.tag_badge>
          <% end %>
        </:tag>
        <:timestamp>
          <.timestamp timestamp={@case.occurred_at || @case.created_at} />
        </:timestamp>
        <:actions>
          <.link :if={can(@current_user) |> create?(Case)} patch={~p"/cases/#{@case}/edit"}>
            {gettext("Edit Case")}
          </.link>
          <.link
            :if={can(@current_user) |> delete?(Case)}
            class="block"
            phx-click={JS.push("delete", value: %{id: @case.id}) |> hide("##{@id}")}
            data-confirm="Are you sure? This will delete the case including all positions"
          >
            {gettext("Delete Case")}
          </.link>
        </:actions>
        <%= if @case.notes != nil do %>
          {String.slice(@case.notes, 0, 400) <>
            if String.length(@case.notes) > 400, do: "...", else: ""}
        <% end %>
      </.card>
    </div>
    """
  end

  defp get_color_for_year_tag(case) do
    year = Cases.get_year(case)

    if year do
      if year == Date.utc_today().year do
        :emerald
      else
        :gray
      end
    end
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
end
