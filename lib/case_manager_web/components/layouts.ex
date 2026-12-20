defmodule CaseManagerWeb.Layouts do
  import CaseManagerWeb.Components.NavigationComponent
  use CaseManagerWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <main class="px-4 py-8 sm:px-6 lg:px-8  tabular-nums slashed-zero">
      <div class="mx-auto max-w-4xl">
        <.flash_group flash={@flash} />
        {render_slot(@inner_block)}
      </div>
    </main>
    """
  end

  @doc """
  Renders the fullscreen layout with flex container and flash messages.

  ## Examples

      <Layouts.fullscreen flash={@flash} current_scope={@current_scope}>
        <h1>Content</h1>
      </Layouts.fullscreen>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  slot :inner_block, required: true

  def fullscreen(assigns) do
    ~H"""
    <main
      data-fullscreen-layout
      class="tabular-nums slashed-zero flex flex-col flex-1 min-h-0 overflow-hidden"
    >
      <div class="flex-1 min-h-0 w-full flex">
        <.flash_group flash={@flash} />
        {render_slot(@inner_block)}
      </div>
    </main>
    """
  end

  @doc "Renders a wide content layout with flash messages."
  attr :flash, :map, required: true
  attr :current_scope, :map, default: nil
  attr :sidebar_id, :string, default: "page-sidebar", doc: "the optional sidebar DOM id"
  attr :sidebar_open?, :boolean, default: false, doc: "whether the mobile sidebar is open"
  attr :sidebar_label, :string, default: "Sidebar", doc: "the mobile sidebar label"
  attr :sidebar_open_event, :string, default: nil, doc: "event used to open the mobile sidebar"
  attr :sidebar_close_event, :string, default: nil, doc: "event used to close the mobile sidebar"

  slot :sidebar,
    doc: "an optional responsive sidebar that stays visible beside long page content"

  slot :inner_block, required: true

  def wide(assigns) do
    ~H"""
    <main class="py-8 tabular-nums slashed-zero">
      <div
        id={@sidebar != [] && @sidebar_id <> "-drawer"}
        class={[@sidebar != [] && "drawer lg:drawer-open"]}
      >
        <input
          :if={@sidebar != []}
          id={@sidebar_id <> "-toggle"}
          type="checkbox"
          class="drawer-toggle"
          checked={@sidebar_open?}
          tabindex="-1"
        />

        <div class={[@sidebar != [] && "drawer-content", "min-w-0"]}>
          <.flash_group flash={@flash} />
          <div class={[
            "px-4 sm:px-6 lg:pr-8",
            @sidebar == [] && "lg:pl-8",
            @sidebar != [] && "lg:pl-8"
          ]}>
            {render_slot(@inner_block)}
          </div>

          <div
            :if={@sidebar != [] && @sidebar_open_event && @sidebar_close_event}
            class="fixed right-5 bottom-5 z-50 lg:hidden"
          >
            <button
              id={@sidebar_id <> "-fab"}
              type="button"
              aria-controls={@sidebar_id}
              aria-expanded={to_string(@sidebar_open?)}
              aria-label={
                if(@sidebar_open?,
                  do: "Close " <> String.downcase(@sidebar_label),
                  else: "Open " <> String.downcase(@sidebar_label)
                )
              }
              phx-click={if(@sidebar_open?, do: @sidebar_close_event, else: @sidebar_open_event)}
              class="btn btn-primary btn-circle btn-lg drawer-button shadow-xl"
            >
              <.icon
                name={if(@sidebar_open?, do: "hero-x-mark", else: "hero-funnel")}
                class="h-6 w-6"
              />
            </button>
          </div>
        </div>

        <div
          :if={@sidebar != []}
          class="drawer-side z-40 lg:sticky lg:top-24 lg:z-auto lg:h-[calc(100dvh-7rem)] lg:self-start lg:overflow-hidden"
        >
          <button
            :if={@sidebar_close_event}
            id={@sidebar_id <> "-overlay"}
            type="button"
            aria-label={"Close " <> String.downcase(@sidebar_label)}
            phx-click={@sidebar_close_event}
            class="drawer-overlay"
          />
          <aside
            id={@sidebar_id}
            class="min-h-full w-[min(22rem,calc(100vw-3rem))] bg-base-200 lg:h-full lg:min-h-0 lg:w-64 lg:overflow-y-auto lg:overscroll-contain"
          >
            <div class="sticky top-0 z-10 flex h-14 items-center justify-between border-b border-base-300 bg-base-200 px-4 lg:hidden">
              <span class="inline-flex items-center gap-2 font-semibold">
                <.icon name="hero-funnel-mini" class="h-4 w-4 text-base-content/60" />
                {@sidebar_label}
              </span>
              <button
                :if={@sidebar_close_event}
                id={@sidebar_id <> "-close"}
                type="button"
                aria-label={"Close " <> String.downcase(@sidebar_label)}
                phx-click={@sidebar_close_event}
                class={[
                  "btn btn-ghost btn-circle btn-sm",
                  if(@sidebar_open?, do: nil, else: "hidden")
                ]}
              >
                <.icon name="hero-x-mark" class="h-5 w-5" />
              </button>
            </div>
            {render_slot(@sidebar)}
          </aside>
        </div>
      </div>
    </main>
    """
  end

  @doc """
  Renders the autocolumn layout with 2-column grid and flash messages.

  ## Examples

      <Layouts.autocolumn flash={@flash} current_scope={@current_scope}>
        <h1>Content</h1>
      </Layouts.autocolumn>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  slot :inner_block, required: true

  def autocolumn(assigns) do
    ~H"""
    <main class="px-4 py-8 sm:px-6 lg:px-8  tabular-nums slashed-zero">
      <div class="mx-auto max-w-6xl md:columns-2 gap-20">
        <.flash_group flash={@flash} />
        {render_slot(@inner_block)}
      </div>
    </main>
    """
  end

  @doc """
  Renders the column layout with scrollable container and flash messages.

  ## Examples

      <Layouts.column flash={@flash} current_scope={@current_scope}>
        <h1>Content</h1>
      </Layouts.column>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  slot :inner_block, required: true

  def column(assigns) do
    ~H"""
    <main
      data-dual-pane-layout
      class="min-h-0 flex-1 overflow-clip px-4 pt-8 sm:px-8 lg:px-10 tabular-nums slashed-zero relative flex flex-col"
    >
      <div class="min-h-0 flex-1 flex flex-col">
        <.flash_group flash={@flash} />
        {render_slot(@inner_block)}
      </div>
    </main>
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id}>
      <.flash kind={:info} title={gettext("Success!")} flash={@flash} />
      <.flash kind={:info_permanent} title={gettext("Success!")} flash={@flash} />
      <.flash kind={:error} title={gettext("Error!")} flash={@flash} />
      <.flash kind={:warning} title={gettext("Warning!")} flash={@flash} />
      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error")}
        phx-connected={hide("#client-error")}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 h-3 w-3 animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error")}
        phx-connected={hide("#server-error")}
        hidden
      >
        {gettext("Hang in there while we get back on track")}
        <.icon name="hero-arrow-path" class="ml-1 h-3 w-3 animate-spin" />
      </.flash>
    </div>
    """
  end
end
