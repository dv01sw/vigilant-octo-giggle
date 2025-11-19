defmodule CaseManagerWeb.Components.MultiSelectComponent do
  @moduledoc """
  A reusable live component for a multi-select input with autocomplete.

  It allows users to select multiple values from a predefined list, and optionally add new custom values.

  ## Assigns

  - `id`: (required) The DOM ID for the component.
  - `form`: (required) The form this component is part of.
  - `field_name`: (required) The name of the field in the form.
  - `label`: (required) The text label for the input.
  - `all_values`: (required) A list of strings representing the available options for autocomplete.
  - `color_function`: (required) A function that receives a selected value and returns a color for its badge.
  - `supports_custom`: (required) A boolean indicating if custom values (not in `all_values`) are allowed.
  - `placeholder`: (optional) The placeholder text for the text input.

  ## Example Usage

  ```elixir
  <.live_component
    module={CaseManagerWeb.Components.MultiSelectComponent}
    id="case_tags"
    form={@form}
    field_name={:tags}
    label="Tags"
    all_values={@all_tags}
    color_function={&get_tag_color/1}
    supports_custom={true}
    placeholder="Add tags..."
  />
  ```
  """
  use CaseManagerWeb, :live_component
  import CaseManagerWeb.Components.FormOptions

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
          <%= for value <- @current_values do %>
            <.tag_badge color={@color_function.(value)}>
              {value}
              <:actions>
                <button
                  type="button"
                  phx-click="remove_value"
                  phx-target={@myself}
                  phx-value-to-remove={value}
                  class="hover:text-red-500 pl-1"
                >
                  ×
                </button>
              </:actions>
            </.tag_badge>
          <% end %>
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

        <div>
          <%= for {suggestion, index} <- Enum.with_index(@suggestions) do %>
            <div
              class={"suggestion #{if index == @selected_index, do: "bg-indigo-200"} rounded-sm p-1"}
              phx-click="select_value"
              phx-target={@myself}
              phx-value-value={suggestion}
            >
              {suggestion}
            </div>
          <% end %>
        </div>

        <%= if Enum.empty?(@current_values) do %>
          <input type="hidden" name={"case[#{@field_name}][]"} value="" />
        <% else %>
          <%= for value <- @current_values do %>
            <input type="hidden" name={"case[#{@field_name}][]"} value={value} />
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  def mount(socket) do
    {:ok, assign(socket, suggestions: [], selected_index: 0)}
  end

  def update(assigns, socket) do
    current_values = get_current_values(assigns.form, assigns.field_name)
    {:ok, assign(socket, assigns) |> assign(:current_values, current_values)}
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
        if value != "" do
          selected = Enum.at(socket.assigns.suggestions, socket.assigns.selected_index) || value
          {:noreply, add_value(socket, selected)}
        else
          {:noreply, socket}
        end

      _ ->
        suggestions = filter_suggestions(socket.assigns.all_values, value)
        {:noreply, assign(socket, suggestions: suggestions, selected_index: 0)}
    end
  end

  def handle_event("remove_value", %{"to-remove" => value}, socket) do
    {:noreply, remove_value(socket, value)}
  end

  def handle_event("select_value", %{"value" => value}, socket) do
    {:noreply, add_value(socket, value)}
  end

  def handle_event("hide_suggestions", _params, socket) do
    {:noreply, assign(socket, suggestions: [])}
  end

  defp get_current_values(form, field_name) do
    case Phoenix.HTML.Form.input_value(form, field_name) do
      values when is_list(values) ->
        Enum.reject(values, &(is_nil(&1) || &1 == ""))

      _ ->
        []
    end
  end

  defp filter_suggestions(all_values, search) do
    search = String.downcase(search)
    Enum.filter(all_values, &String.contains?(String.downcase(&1), search))
  end

  defp add_value(socket, value) do
    current_values = socket.assigns.current_values
    supports_custom = socket.assigns.supports_custom
    all_values = socket.assigns.all_values

    cond do
      value in current_values || value == "" ->
        socket

      supports_custom || value in all_values ->
        assign(socket,
          current_values: current_values ++ [value],
          suggestions: [],
          selected_index: 0
        )

      true ->
        socket
    end
  end

  defp remove_value(socket, value) do
    assign(socket,
      current_values:
        Enum.reject(
          socket.assigns.current_values,
          &(&1 == value || &1 == to_atom_if_exists(value))
        )
    )
  end

  defp update_selected_index(socket, direction) do
    update(
      socket,
      :selected_index,
      &rem(
        &1 + direction + length(socket.assigns.suggestions),
        max(1, length(socket.assigns.suggestions))
      )
    )
  end
end
