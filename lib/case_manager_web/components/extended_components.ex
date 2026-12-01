defmodule CaseManagerWeb.ExtendedComponents do
  use Phoenix.Component
  use CaseManagerWeb, :verified_routes

  import Flop.Phoenix
  import CaseManagerWeb.CoreComponents
  alias Phoenix.LiveView.JS

  attr :fields, :list, required: true
  attr :meta, Flop.Meta, required: true
  attr :id, :string, default: nil
  attr :on_change, :string, default: "update-filter"
  attr :target, :string, default: nil
  attr :class, :string, default: nil
  attr :layout, :atom, values: [:responsive, :vertical], default: :responsive
  attr :density, :atom, values: [:default, :compact], default: :default
  slot :inner_block

  def filter_form(%{meta: meta} = assigns) do
    assigns = assign(assigns, form: Phoenix.Component.to_form(meta), meta: nil)

    ~H"""
    <.form
      for={@form}
      id={@id}
      phx-target={@target}
      phx-change={@on_change}
      phx-submit={@on_change}
      class={[
        "grid",
        if(@layout == :vertical, do: "grid-cols-1", else: "grid-cols-1 sm:grid-cols-2"),
        "gap-x-4 gap-y-0",
        @density == :compact &&
          "filter-form-compact text-sm [&_.fieldset]:mb-1 [&_.input]:h-9 [&_.input]:min-h-9 [&_.label]:min-h-0 [&_.label]:py-0.5 [&_.select]:h-9 [&_.select]:min-h-9",
        @class
      ]}
    >
      <.filter_fields :let={i} form={@form} fields={@fields}>
        <.input
          field={i.field}
          label={i.label}
          type={i.type}
          phx-debounce={150}
          {i.rest}
        />
      </.filter_fields>
      {render_slot(@inner_block, @form)}
      <!--<button class="button hero-x-circle-solid" name="reset">reset</button>-->
    </.form>
    """
  end

  attr :nationalities, :any, required: true
  attr :use_bold, :boolean, default: false

  def nationalities_summary(assigns) do
    ~H"""
    <%= if is_list(@nationalities) and length(@nationalities) > 0 do %>
      <%= for {%CaseManager.CaseNationalities.CaseNationality{} = nat, index} <- Enum.with_index(@nationalities) do %>
        <%= if index > 0 do %>
          ,
        <% end %>
        <span class={@use_bold && "font-bold"}>
          {CaseManager.CountryCodes.get_full_name(nat.country)}:
        </span>
        {nat.count || "?"}
      <% end %>
    <% else %>
      None
    <% end %>
    """
  end

  attr :case_positions, :list, default: []
  attr :width, :string, default: "w-full"
  attr :height, :string, default: "h-[300px]"
  attr :padding, :string, default: "p-20"
  attr :render_empty, :boolean, default: false

  def map(assigns) do
    ~H"""
    <CaseManagerWeb.LiveMap.MapComponent.map
      id="case-map"
      case_positions={@case_positions}
      width={@width}
      height={@height}
      padding={@padding}
      render_empty={@render_empty}
      tools={CaseManagerWeb.LiveMap.MapComponent.preview_tools()}
      controls={[]}
      zoom_to_cases={true}
      map_class="embedded"
    />
    """
  end

  attr :meta, Flop.Meta, required: true
  attr :path, :any, required: true
  attr :page_links, :any, default: 8

  def pagination(assigns) do
    ~H"""
    <Flop.Phoenix.pagination
      meta={@meta}
      path={@path}
      class="flex justify-center gap-2 mt-4"
      page_list_attrs={[
        class:
          "flex order-2 gap-2 py-2 px-3 [&>*:nth-child(n+6)]:hidden sm:[&>*:nth-child(n+6)]:block"
      ]}
      page_link_attrs={[
        class:
          "shadow rounded-lg space-x-4 bg-primary text-primary-content hover:bg-primary-highlight py-2 px-2 sm:px-3"
      ]}
      current_page_link_attrs={[
        class:
          "shadow rounded-lg space-x-4 bg-secondary text-secondary-content hover:bg-secondary-highlight py-2 px-2 sm:px-3"
      ]}
      page_links={@page_links}
    >
      <:previous attrs={[class: "order-1 py-2 px-3 "]}>Previous</:previous>
      <:next attrs={[class: "order-3 py-2 px-3 "]}>Next</:next>
    </Flop.Phoenix.pagination>
    """
  end

  attr :items, :list, required: true
  attr :class, :string, default: ""
  attr :chevron, :boolean, default: true
  slot :label, required: true

  attr :rest, :global,
    include:
      ~w(autocomplete name rel action enctype method novalidate target multipart aria-label),
    doc: "the arbitrary HTML attributes to apply to the form tag"

  def dropdown(assigns) do
    ~H"""
    <li class={["dropdown", @class, @chevron && "chevron"]}>
      <div
        tabindex="0"
        role="button"
        class="font-medium text-content-primary focus-visible:text-inherit! focus-visible:ring-2 rounded-field cursor-pointer"
        {@rest}
      >
        {render_slot(@label)}
      </div>
      <ul
        tabindex="-1"
        class="dropdown-content menu bg-base-100 rounded-box z-1 w-52 p-2 mt-1 shadow-sm"
      >
        <%= for sub_item <- @items do %>
          <li>
            <.dropdown_item {sub_item} />
          </li>
        <% end %>
      </ul>
    </li>
    """
  end

  attr :label, :string, required: true
  attr :to, :any, required: true
  attr :method, :any, default: nil

  attr :rest, :global,
    include: ~w(data-phx-theme phx-click),
    doc: "the arbitrary HTML attributes to apply to the dropdown item link"

  defp dropdown_item(assigns) do
    ~H"""
    <%= if @method do %>
      <.link
        href={@to}
        method={@method}
        class="text-sm text-base-content focus-visible:ring-2 focus-visible:ring-primary focus-visible:ring-offset-2 focus-visible:ring-offset-base-100 rounded"
        {@rest}
      >
        {@label}
      </.link>
    <% else %>
      <.link
        href={@to}
        class="text-sm text-base-content focus-visible:ring-2 focus-visible:ring-primary focus-visible:ring-offset-2 focus-visible:ring-offset-base-100 rounded"
        {@rest}
      >
        {@label}
      </.link>
    <% end %>
    """
  end

  def theme_toggle(assigns) do
    ~H"""
    <.dropdown
      chevron={false}
      items={[
        %{
          label: "Light",
          to: "#",
          "data-phx-theme": "light",
          "phx-click": JS.dispatch("phx:set-theme")
        },
        %{
          label: "Dark",
          to: "#",
          "data-phx-theme": "dark",
          "phx-click": JS.dispatch("phx:set-theme")
        },
        %{
          label: "System",
          to: "#",
          "data-phx-theme": "system",
          "phx-click": JS.dispatch("phx:set-theme")
        }
      ]}
      class="dropdown-end"
    >
      <:label>
        <div class="btn btn-ghost btn-circle p-0 w-10 h-10">
          <span class="sr-only">Toggle theme</span>
          <.icon name="hero-sun" class="w-6 h-6" />
        </div>
      </:label>
    </.dropdown>
    """
  end

  attr :color, :string, required: true

  def avatar(assigns) do
    ~H"""
    <div class="btn btn-ghost btn-circle avatar w-10 h-10" style={"background-color: #{@color}"}>
      <.icon name="hero-user" class="w-5 h-5 text-white" />
    </div>
    """
  end

  attr :count, :integer, default: 0

  def column_toggle_button(assigns) do
    ~H"""
    <button
      phx-hook="ColumnToggle"
      id="column-toggle"
      type="button"
      aria-controls="right-column"
      aria-expanded="true"
      data-count={@count}
      class="fixed fab top-18 right-4 z-1 btn btn-accent text-white hover:brightness-90 transition-all duration-300 min-h-10 flex items-center justify-center px-2 gap-2 rounded-lg border-2 border-accent-content/20 -rotate-90 origin-right focus-visible:ring-2 focus-visible:ring-accent focus-visible:ring-offset-2 focus-visible:ring-offset-base-100"
    >
      <span class="close-text text-md font-semibold whitespace-nowrap">Close log entries</span>
      <.icon
        name="hero-chevron-right"
        class="h-5 w-5 toggle-icon transition-transform duration-300 block"
      />
      <span class="event-count hidden text-md font-semibold whitespace-nowrap">
        {@count} log entries
      </span>
    </button>
    """
  end

  attr :navigate, :any, required: true

  def bottom_bar_back_link(assigns) do
    ~H"""
    <div class="shadow-lg z-10 shrink-0 -mx-4 sm:-mx-8 lg:-mx-10 bg-indigo-100">
      <.back class="!mt-0 p-2 w-full" navigate={@navigate}>Return to overview</.back>
    </div>
    """
  end

  def boat_color(color) when is_atom(color), do: color
  def boat_color(color) when is_binary(color), do: String.to_existing_atom(color)

  attr :colors, :list, default: []
  attr :small, :boolean, default: true
  attr :class, :string, default: ""

  def boat_color_badges(assigns) do
    ~H"""
    <span class={["inline-flex flex-wrap items-center gap-1", @class]}>
      <.tag_badge :for={color <- @colors} small={@small} color={boat_color(color)}>
        {Phoenix.Naming.humanize(to_string(color))}
      </.tag_badge>
    </span>
    """
  end

  attr :attachment, :map, required: true
  attr :lightbox_group, :string, default: nil
  attr :lightbox_index, :integer, default: nil
  attr :class, :string, default: nil

  def attachment(assigns) do
    assigns =
      assigns
      |> assign(:attachment_name, attachment_name(assigns.attachment))
      |> assign(:image_attachment?, CaseManager.Uploads.image_attachment?(assigns.attachment))

    ~H"""
    <%= if @image_attachment? do %>
      <div class={["space-y-1", @class]}>
        <a
          href={~p"/attachments/#{@attachment.id}/file"}
          class="block overflow-hidden rounded-xl bg-base-200/70 ring-1 ring-black/5"
          data-lightbox-trigger={@lightbox_group && ""}
          data-lightbox-group={@lightbox_group}
          data-lightbox-index={@lightbox_index}
        >
          <img
            src={~p"/attachments/#{@attachment.id}/file?variant=thumb"}
            srcset={
              [
                "#{~p"/attachments/#{@attachment.id}/file?variant=thumb"} 320w",
                "#{~p"/attachments/#{@attachment.id}/file?variant=medium"} 800w",
                "#{~p"/attachments/#{@attachment.id}/file?variant=large"} 1600w"
              ]
              |> Enum.join(", ")
            }
            sizes="(max-width: 768px) 100vw, 800px"
            alt={@attachment_name}
            class="w-full cursor-zoom-in rounded-xl object-cover"
          />
        </a>
        <a
          href={~p"/attachments/#{@attachment.id}/file"}
          class="block text-xs text-gray-500 underline-offset-2 hover:text-gray-700 hover:underline"
          data-lightbox-filename-source={@lightbox_group && ""}
        >
          {@attachment_name}
        </a>
      </div>
    <% else %>
      <a
        href={~p"/attachments/#{@attachment.id}/file"}
        target="_blank"
        rel="noopener noreferrer"
        class={[
          "group flex items-center gap-3 rounded-xl border border-base-300 bg-base-100 px-4 py-3 shadow-sm transition hover:border-primary/40 hover:bg-base-200/60",
          @class
        ]}
      >
        <div class="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-base-200 text-slate-500 transition group-hover:text-primary">
          <.icon name="hero-document" class="h-5 w-5" />
        </div>
        <div class="min-w-0">
          <p class="truncate text-sm font-medium text-base-content">
            {@attachment_name}
          </p>
        </div>
      </a>
    <% end %>
    """
  end

  def attachment_name(%{original_filename: filename, path: path}) when is_binary(filename) do
    case String.trim(filename) do
      "" -> Path.basename(path)
      trimmed_filename -> trimmed_filename
    end
  end

  def attachment_name(%{path: path}), do: Path.basename(path)
end
