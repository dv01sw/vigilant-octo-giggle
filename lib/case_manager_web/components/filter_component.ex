defmodule CaseManagerWeb.Components.FilterComponent do
  use CaseManagerWeb, :live_component

  @impl true
  def mount(socket), do: {:ok, assign(socket, search_term: "")}

  @impl true
  def update(assigns, socket) do
    search_term = socket.assigns[:search_term] || ""
    selected_values = assigns.selection_values_fn.(assigns.filter || %{})
    selected_items = assigns.selected_items_fn.(selected_values)
    suggestions = assigns.options_provider.(search_term)

    {:ok,
     socket
     |> assign(assigns)
     |> assign(:selected_values, selected_values)
     |> assign(:selected_value_set, MapSet.new(selected_values))
     |> assign(:selected_items, selected_items)
     |> assign(:suggestions, suggestions)
     |> assign(:options, options(assigns, selected_items, suggestions, search_term))}
  end

  @impl true
  def handle_event("search", %{"value" => search_term}, socket) do
    suggestions = socket.assigns.options_provider.(search_term)

    {:noreply,
     socket
     |> assign(:search_term, search_term)
     |> assign(:suggestions, suggestions)
     |> assign(
       :options,
       options(socket.assigns, socket.assigns.selected_items, suggestions, search_term)
     )}
  end

  @impl true
  def handle_event("clear_all", _params, socket) do
    {:noreply,
     socket
     |> assign(:selected_values, [])
     |> assign(:selected_value_set, MapSet.new())
     |> assign(:selected_items, [])
     |> assign(
       :options,
       options(socket.assigns, [], socket.assigns.suggestions, socket.assigns.search_term)
     )
     |> push_event("dispatch_change", %{id: socket.assigns.form.id})}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div id={@id} class="fieldset mb-2 break-inside-avoid">
      <label for={"#{@id}-search"}><span class="label mb-1">{@label}</span></label>
      <input type="hidden" name={"filters[#{@filter_index}][field]"} value={@filter_field} />
      <input type="hidden" name={"filters[#{@filter_index}][op]"} value="in" />
      <input type="hidden" name={"filters[#{@filter_index}][value][]"} value="" />

      <details class="dropdown w-full" phx-click-away={JS.remove_attribute("open")}>
        <summary class="select flex w-full cursor-pointer list-none items-center justify-between gap-3 text-left">
          <span class="truncate text-sm">{selected_summary(assigns)}</span>
          <.icon name="hero-chevron-down" class="h-4 w-4 shrink-0 text-base-content/60" />
        </summary>
        <div class="dropdown-content z-1 mt-2 w-full rounded-2xl border border-base-300 bg-base-100 p-3 shadow-xl">
          <input
            id={"#{@id}-search"}
            type="search"
            value={@search_term}
            placeholder={@search_placeholder}
            autocomplete="off"
            phx-keyup="search"
            phx-debounce="150"
            phx-target={@myself}
            phx-hook="PreventEnterSubmit"
            class="input input-bordered mb-3 w-full"
          />
          <div class="max-h-72 overflow-y-auto pr-1">
            <button
              type="button"
              phx-click="clear_all"
              phx-target={@myself}
              class="mb-2 flex w-full cursor-pointer items-center gap-3 rounded-xl px-2 py-2 text-left text-sm transition hover:bg-base-200"
            >
              <input
                type="checkbox"
                class="checkbox checkbox-sm pointer-events-none"
                checked={Enum.empty?(@selected_values)}
                readonly
              />
              <span class="font-medium text-base-content">{@all_label}</span>
            </button>
            <%= for option <- @options do %>
              <label
                for={"#{@id}-option-#{@option_id_fn.(option)}"}
                class="flex cursor-pointer items-center gap-3 rounded-lg px-2 py-1.5 text-sm transition hover:bg-base-200"
              >
                <input
                  id={"#{@id}-option-#{@option_id_fn.(option)}"}
                  type="checkbox"
                  name={"filters[#{@filter_index}][value][]"}
                  value={@option_value_fn.(option)}
                  checked={MapSet.member?(@selected_value_set, @option_value_fn.(option))}
                  class="checkbox checkbox-sm"
                />
                <span class="flex min-w-0 flex-1 items-center justify-between gap-3">
                  <span class="truncate font-medium text-base-content">
                    {@option_label_fn.(option)}
                  </span>
                  <span class="shrink-0 text-xs text-base-content/60">
                    {@option_detail_fn.(option)}
                  </span>
                </span>
              </label>
            <% end %>
            <p :if={@options == []} class="px-2 py-6 text-center text-sm text-base-content/60">
              {@empty_message}
            </p>
          </div>
        </div>
      </details>
    </div>
    """
  end

  defp options(assigns, selected_items, suggestions, search_term) do
    options =
      selected_items
      |> Kernel.++(suggestions)
      |> Enum.uniq_by(assigns.option_id_fn)

    if String.trim(search_term) == "" do
      Enum.sort_by(options, assigns.options_sort_fn)
    else
      options
    end
  end

  defp selected_summary(%{selected_items: []} = assigns), do: assigns.all_label
  defp selected_summary(%{selected_items: [item]} = assigns), do: assigns.option_label_fn.(item)

  defp selected_summary(%{selected_items: [first, second]} = assigns),
    do: "#{assigns.option_label_fn.(first)}, #{assigns.option_label_fn.(second)}"

  defp selected_summary(assigns),
    do: "#{length(assigns.selected_items)} #{assigns.plural_label} selected"
end
