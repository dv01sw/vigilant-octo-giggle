defmodule CaseManagerWeb.ExtendedComponents do
  use Phoenix.Component

  import Flop.Phoenix
  import CaseManagerWeb.CoreComponents
  alias Phoenix.LiveView.JS

  attr :fields, :list, required: true
  attr :meta, Flop.Meta, required: true
  attr :id, :string, default: nil
  attr :on_change, :string, default: "update-filter"
  attr :target, :string, default: nil
  attr :class, :string, default: nil

  def filter_form(%{meta: meta} = assigns) do
    # Convert datetime filters back to date format
    filters =
      meta.flop.filters
      |> Enum.map(fn
        %{field: :occurred_at, value: value} = filter when not is_nil(value) ->
          %{filter | value: value |> String.split("T") |> hd()}

        filter ->
          filter
      end)

    meta = %{meta | flop: %{meta.flop | filters: filters}}
    assigns = assign(assigns, form: Phoenix.Component.to_form(meta), meta: nil)

    ~H"""
    <.form
      for={@form}
      id={@id}
      phx-target={@target}
      phx-change={@on_change}
      phx-submit={@on_change}
      class={["grid grid-cols-1 sm:grid-cols-2 gap-x-4 gap-y-2", @class]}
    >
      <.filter_fields :let={i} form={@form} fields={@fields}>
        <.input
          field={i.field}
          label={i.label}
          type={i.type}
          phx-debounce={150}
          class="inline mr-0"
          label_class="mr-2 inline"
          {i.rest}
        />
      </.filter_fields>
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

  def map(assigns) do
    ~H"""
    <div
      :if={!Enum.empty?(@case_positions)}
      id="case-map"
      class={"map #{@width} #{@height} #{@padding}"}
      phx-hook="Mapbox"
      phx-update="ignore"
      data-token={Application.get_env(:case_manager, :map_box_token, "")}
      data-case-positions={JSON.encode!(@case_positions)}
      data-zoom-to-cases="true"
    >
    </div>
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

  def theme_toggle(assigns) do
    ~H"""
    <div class="relative" phx-click-away={JS.hide(to: "#theme-menu")}>
      <button
        type="button"
        phx-click={
          JS.toggle(
            to: "#theme-menu",
            in: {"ease-out duration-100", "opacity-0 scale-95", "opacity-100 scale-100"},
            out: {"ease-out duration-75", "opacity-100 scale-100", "opacity-0 scale-95"}
          )
        }
        class="flex items-center justify-center w-10 h-10 rounded-full focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-offset-base-300 focus:ring-primary"
      >
        <span class="sr-only">Toggle theme</span>
        <.icon name="hero-sun" class="w-6 h-6" />
      </button>
      <div
        id="theme-menu"
        class="absolute right-0 w-48 py-2 mt-2 bg-base-100 text-base-content rounded-md shadow-xl z-20"
        style="display: none;"
      >
        <a
          href="#"
          data-phx-theme="light"
          phx-click={JS.dispatch("phx:set-theme")}
          class="block px-4 py-2 text-sm hover:bg-base-200"
          role="menuitem"
        >
          Light
        </a>
        <a
          href="#"
          data-phx-theme="dark"
          phx-click={JS.dispatch("phx:set-theme")}
          class="block px-4 py-2 text-sm hover:bg-base-200"
          role="menuitem"
        >
          Dark
        </a>
        <a
          href="#"
          data-phx-theme="system"
          phx-click={JS.dispatch("phx:set-theme")}
          class="block px-4 py-2 text-sm hover:bg-base-200"
          role="menuitem"
        >
          System
        </a>
      </div>
    </div>
    """
  end

  def column_toggle_button(assigns) do
    ~H"""
    <button
      phx-hook="ColumnToggle"
      id="column-toggle"
      class="fixed top-20 right-4 z-1 p-2 rounded-full bg-accent text-white hover:brightness-90 transition-all duration-300 min-w-10 flex items-center justify-center px-4 gap-2"
    >
      <span class="close-text text-md font-semibold whitespace-nowrap">Close messages</span>
      <.icon
        name="hero-chevron-right"
        class="h-5 w-5 toggle-icon transition-transform duration-300 block"
      />
      <span class="event-count hidden text-md font-semibold whitespace-nowrap"></span>
    </button>
    """
  end

  attr :navigate, :any, required: true

  def bottom_bar_back_link(assigns) do
    ~H"""
    <div class="shadow-lg z-10 fixed bottom-0 right-0 left-0 bg-indigo-100">
      <.back class="!mt-0 p-2 w-screen" navigate={@navigate}>Return to overview</.back>
    </div>
    """
  end
end
