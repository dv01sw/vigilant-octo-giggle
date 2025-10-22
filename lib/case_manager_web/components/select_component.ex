defmodule CaseManagerWeb.Components.SelectComponent do
  use CaseManagerWeb, :live_component

  def render(assigns) do
    ~H"""
    <div
      class="flex flex-row items-baseline gap-4 break-inside-avoid"
      phx-target={@myself}
      id={@id}
      phx-click-away="hide_suggestions"
    >
      <.label>{@label}</.label>
      <div class="w-full">
        <div class=" flex-wrap items-center gap-1">
          <%!-- We add an empty input first, otherwise when removing all items the form would be missing the field in the parameters completely and therefore the deletion would not be processed. --%>
          <input type="hidden" name={"case[#{@field_name}][]"} />
          <.inputs_for :let={f} field={@form[@field_name]}>
            <.tag_badge color={@color_function.(f[:type].value)}>
              {f[:name].value}
              <:actions>
                <button
                  type="button"
                  phx-click="autocomplete_remove"
                  phx-target={@myself}
                  phx-value-index={f.index}
                  class="hover:text-red-500 pl-1"
                >
                  ×
                </button>
              </:actions>
            </.tag_badge>

            <.input field={f[:id]} type="hidden" />
            <.input field={f[:name]} type="hidden" />
            <input type="hidden" name={"case[#{@field_name}_sort][]"} value={f.index} />
          </.inputs_for>
        </div>
        <.input
          field={@form[:"new_#{@field_name}"]}
          type="text"
          placeholder={@placeholder}
          phx-keyup="autocomplete_key"
          onkeydown="return (event.keyCode!=13);"
          phx-target={@myself}
          autocomplete="off"
        />
        <input type="hidden" name={"case[#{@field_name}_drop][]"} />

        <div>
          <%= for {suggestion, index} <- Enum.with_index(@suggestions) do %>
            <div
              class={"suggestion #{if index == @selected_index, do: "bg-indigo-200"} rounded-sm p-1"}
              phx-click="autocomplete_select"
              phx-target={@myself}
              phx-value-index={index}
            >
              {suggestion.name}
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  def mount(socket) do
    {:ok, assign(socket, suggestions: [], selected_index: 0)}
  end

  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end

  def handle_event("autocomplete_key", %{"key" => key, "value" => value}, socket) do
    case key do
      "ArrowDown" ->
        {:noreply, update_selected_index(socket, 1)}

      "ArrowUp" ->
        {:noreply, update_selected_index(socket, -1)}

      key when key in ["Escape", "Tab"] ->
        {:noreply, assign(socket, suggestions: [])}

      "Enter" ->
        selected = get_from_suggestions(socket, socket.assigns.selected_index) || %{name: value}
        {:noreply, socket.assigns.on_select.(socket, selected)}

      _ ->
        suggestions = socket.assigns.search_function.(value)
        {:noreply, assign(socket, suggestions: suggestions, selected_index: 0)}
    end
  end

  ## In real life there seems to be always a value, but to make tests easier
  ## this def allows events without value
  def handle_event("autocomplete_key", %{"key" => key}, socket) do
    handle_event("autocomplete_key", %{"key" => key, "value" => ""}, socket)
  end

  def handle_event("autocomplete_remove", %{"index" => index}, socket) do
    {:noreply, socket.assigns.on_remove.(socket, index)}
  end

  def handle_event("autocomplete_select", %{"index" => index}, socket) do
    {int, _} = Integer.parse(index)
    selected = get_from_suggestions(socket, int)
    {:noreply, socket.assigns.on_select.(socket, selected)}
  end

  def handle_event("hide_suggestions", _params, socket) do
    {:noreply, assign(socket, suggestions: [])}
  end

  defp get_from_suggestions(socket, index) do
    Enum.at(socket.assigns.suggestions, index)
  end

  @doc """
  Calculates the next selected index in a circular manner.

  ## Parameters
    - current_index: The currently selected index
    - direction: 1 for next, -1 for previous
    - list_length: The length of the list being navigated

  ## Returns
    The new index, wrapped around if necessary

  ## Examples
      iex> circular_index(0, 1, 3)
      1

      iex> circular_index(2, 1, 3)
      0

      iex> circular_index(0, -1, 3)
      2
  """
  def circular_index(_current_index, _direction, 0), do: 0

  def circular_index(current_index, direction, list_length) do
    rem(current_index + direction + list_length, list_length)
  end

  defp update_selected_index(socket, direction) do
    update(
      socket,
      :selected_index,
      &circular_index(
        &1,
        direction,
        length(socket.assigns.suggestions)
      )
    )
  end
end
