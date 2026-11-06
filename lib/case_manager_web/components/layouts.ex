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
    <main class="tabular-nums slashed-zero flex flex-col flex-1 overflow-hidden">
      <div class="flex-1 w-full flex">
        <.flash_group flash={@flash} />
        {render_slot(@inner_block)}
      </div>
    </main>
    """
  end

  @doc "Renders a wide content layout with flash messages."
  attr :flash, :map, required: true
  attr :current_scope, :map, default: nil
  slot :inner_block, required: true

  def wide(assigns) do
    ~H"""
    <main class="px-4 py-8 sm:px-6 lg:px-8 tabular-nums slashed-zero">
      <div class="mx-auto max-w-7xl">
        <.flash_group flash={@flash} />
        {render_slot(@inner_block)}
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
