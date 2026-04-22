defmodule CaseManagerWeb.Components.SelectComponent do
  @moduledoc """
  A reusable live component for managing associations and lists with autocomplete functionality.

  This component allows users to select and manage multiple items through a form interface
  with typeahead suggestions. It supports two modes: `:assoc` for managing associations
  (where each item has both an ID and a name) and `:list` for managing simple lists of values.

  ## Assigns

  - `id`: (required) The DOM ID for the component
  - `form`: (required) The form this component is part of
  - `field_name`: (required) The name of the field in the form
  - `label`: (required) The text label for the input
  - `color_function`: (required) A function that receives a selected value and returns a color for its badge
  - `mode`: (optional) Either `:assoc` (default) for associations or `:list` for simple lists
  - `allow_custom`: (optional) Whether to allow custom values (default: true)
  - `all_values`: (optional) A list of all possible values for list mode when no search function is provided
  - `search_function`: (optional) A 1-arity function that receives a search term and returns suggestions
  - `label_fn`: (optional) A function to format items for display (defaults based on mode)
  - `placeholder`: (optional) The placeholder text for the text input
  - `owner`: (optional) The parent LiveView process to send updates to



  ## Example Usage

  ### Association Mode (default)
  ```elixir
  <.live_component
    module={CaseManagerWeb.Components.SelectComponent}
    id="case_tags"
    form={@form}
    field_name={:tags}
    label="Tags"
    search_function={&search_tags/1}
    color_function={& &1.color}
    placeholder="Search tags..."
  />
  ```

  ### List Mode
  ```elixir
  <.live_component
    module={CaseManagerWeb.Components.SelectComponent}
    id="boat_colors"
    form={@form}
    field_name={:boat_colors}
    label="Boat Colors"
    all_values={["red", "blue", "green"]}
    allow_custom={false}
    mode={:list}
    color_function={&color_for_boat/1}
    placeholder="Select colors..."
  />
  ```

  ## Form Structure

  - In `:assoc` mode: The component expects the form field to be a list of maps with `:id` and `:name` keys.
    It automatically handles hidden inputs for the association IDs and maintains sort order.
  - In `:list` mode: The component manages a simple list of string values.

  ## Custom Values

  When `allow_custom` is true, users can enter values not present in the suggestions:
  - In `:assoc` mode: Custom values are added as maps with a `:name` field
  - In `:list` mode: Custom values are added as strings

  ## TODOs
  - The search function should run both query as well as search space through the label_fn.
  - For this we need a better default of label_fn: Currently its being set as default inside the render cycle and is then nil if not specifically set in the invocation.

  """

  use CaseManagerWeb, :live_component
  alias Ecto.Changeset

  def render(assigns) do
    ~H"""
    <div
      class="fieldset mb-2 break-inside-avoid"
      phx-target={@myself}
      id={@id}
      phx-click-away="hide_suggestions"
    >
      <label :if={@label} for={Phoenix.HTML.Form.input_id(@form, :"new_#{@field_name}")}>
        <span class="label mb-1">{@label}</span>
      </label>
      <div class="w-full relative">
        <div class="flex flex-wrap items-center gap-1">
          <%= if (@mode || :assoc) == :assoc do %>
            <.inputs_for_assoc
              form={@form}
              color_function={@color_function}
              field_name={@field_name}
              target={@myself}
              label_fn={@label_fn}
            />
          <% else %>
            <.inputs_for_list
              form={@form}
              color_function={@color_function}
              field_name={@field_name}
              target={@myself}
              label_fn={@label_fn}
            />
          <% end %>
        </div>
        <input
          id={Phoenix.HTML.Form.input_id(@form, :"new_#{@field_name}")}
          name={Phoenix.HTML.Form.input_name(@form, :"new_#{@field_name}")}
          value={Phoenix.HTML.Form.input_value(@form, :"new_#{@field_name}")}
          type="text"
          class="input input-bordered w-full mt-1"
          placeholder={@placeholder}
          phx-keyup="autocomplete_key"
          onkeydown="return (event.keyCode!=13);"
          phx-target={@myself}
          autocomplete="off"
        />
        <input type="hidden" name={"case[#{@field_name}_drop][]"} />

        <div
          :if={@suggestions != []}
          class="absolute z-50 w-full mt-1 bg-base-100 border border-base-300 rounded-md shadow-lg max-h-60 overflow-y-auto"
        >
          <%= for {suggestion, index} <- Enum.with_index(@suggestions) do %>
            <div
              class={[
                "suggestion p-2 cursor-pointer hover:bg-base-200",
                index == @selected_index && "bg-indigo-100 dark:bg-indigo-900"
              ]}
              phx-click="select_value"
              phx-target={@myself}
              phx-value-index={index}
            >
              {@label_fn.(suggestion)}
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp inputs_for_assoc(assigns) do
    ~H"""
    <%!-- We add an empty input first, otherwise when removing all items the form would be missing the field in the parameters completely and therefore the deletion would not be processed. --%>
    <input type="hidden" name={"case[#{@field_name}][]"} />
    <.inputs_for :let={f} field={@form[@field_name]} skip_hidden={true}>
      <% name_val = @label_fn.(f.data) || Phoenix.HTML.Form.input_value(f, :name) %>
      <.tag_badge color={@color_function.(f.data)} class="mb-1">
        {name_val}
        <:actions>
          <button
            type="button"
            phx-click="remove_value"
            phx-target={@target}
            phx-value-index={f.index}
            class="hover:text-red-500 pl-1 cursor-pointer"
          >
            ×
          </button>
        </:actions>
      </.tag_badge>

      <.input field={f[:id]} type="hidden" />
      <.input field={f[:name]} type="hidden" />
      <input type="hidden" name={"case[#{@field_name}_sort][]"} value={f.index} />
    </.inputs_for>
    """
  end

  defp inputs_for_list(assigns) do
    ~H"""
    <% values = Phoenix.HTML.Form.input_value(@form, @field_name) || [] %>
    <%= for {value, idx} <- Enum.with_index(values) do %>
      <.tag_badge color={@color_function.(value)} class="mb-1">
        {@label_fn.(value)}
        <:actions>
          <button
            type="button"
            phx-click="remove_value"
            phx-target={@target}
            phx-value-index={idx}
            class="hover:text-red-500 pl-1"
          >
            ×
          </button>
        </:actions>
      </.tag_badge>
      <input type="hidden" name={"case[#{@field_name}][]"} value={@label_fn.(value)} />
    <% end %>
    <%= if Enum.empty?(values) do %>
      <input type="hidden" name={"case[#{@field_name}][]"} value="" />
    <% end %>
    """
  end

  def mount(socket) do
    {:ok, assign(socket, suggestions: [], selected_index: 0)}
  end

  def update(assigns, socket) do
    # Set defaults that will be available during both render and event handling
    assigns =
      assigns
      |> Map.put_new(:mode, :assoc)
      |> Map.put_new(:allow_custom, true)
      |> Map.put_new(:all_values, [])
      |> Map.put_new(:label_fn, default_label_fn(assigns[:mode] || :assoc))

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
        selected = get_selected(socket, value)

        {:noreply, handle_select(socket, selected)}

      _ ->
        {:noreply,
         assign(
           socket,
           suggestions: get_suggestions(socket, value),
           selected_index: 0
         )}
    end
  end

  ## In real life there seems to be always a value, but to make tests easier
  ## this def allows events without value
  def handle_event("autocomplete_key", %{"key" => key}, socket) do
    handle_event("autocomplete_key", %{"key" => key, "value" => ""}, socket)
  end

  def handle_event("remove_value", %{"index" => index}, socket) do
    {:noreply, handle_remove(socket, index)}
  end

  def handle_event("select_value", %{"index" => index}, socket) do
    {int, _} = Integer.parse(index)
    selected = get_from_suggestions(socket, int)
    {:noreply, handle_select(socket, selected)}
  end

  def handle_event("hide_suggestions", _params, socket) do
    {:noreply, assign(socket, suggestions: [])}
  end

  defp get_from_suggestions(socket, index) do
    Enum.at(socket.assigns.suggestions, index)
  end

  defp get_suggestions(socket, value) do
    case socket.assigns[:search_function] do
      fun when is_function(fun, 1) ->
        fun.(value)

      _ ->
        av = socket.assigns[:all_values] || []
        q = String.downcase(to_string(value || ""))

        Enum.filter(av, fn v ->
          String.contains?(String.downcase(to_string(v)), q)
        end)
    end
  end

  defp get_selected(socket, value) do
    base_selected = get_from_suggestions(socket, socket.assigns.selected_index)

    cond do
      not is_nil(base_selected) ->
        base_selected

      socket.assigns[:allow_custom] && socket.assigns[:mode] == :assoc ->
        %{name: value}

      socket.assigns[:allow_custom] && String.trim(to_string(value)) != "" ->
        value

      true ->
        nil
    end
  end

  defp handle_select(socket, selected) do
    if is_nil(selected) do
      assign(socket, suggestions: [], selected_index: 0)
    else
      change =
        socket.assigns.form.source
        |> add_to_changeset(socket.assigns.field_name, selected, socket.assigns[:mode])

      owner = socket.assigns[:owner]

      if owner do
        send_update(owner, form: to_form(change))
      end

      assign(socket, suggestions: [], selected_index: 0)
    end
  end

  defp handle_remove(socket, index) do
    change =
      socket.assigns.form.source
      |> remove_from_changeset(socket.assigns.field_name, index, socket.assigns[:mode])

    owner = socket.assigns[:owner]

    if owner do
      send_update(owner, form: to_form(change))
    end

    socket
  end

  # sobelow_skip ["DOS.BinToAtom"]
  defp add_to_changeset(changeset, field_name, item, mode) do
    existing = Changeset.get_field(changeset, field_name, [])

    case mode do
      :assoc ->
        changeset
        |> Changeset.put_assoc(field_name, existing ++ [item])
        |> Changeset.change(%{:"new_#{field_name}" => ""})

      _ ->
        updated = (existing || []) ++ [item]

        changeset
        |> Changeset.put_change(field_name, updated)
    end
  end

  defp remove_from_changeset(changeset, field_name, index, mode) do
    list = Changeset.get_field(changeset, field_name, [])
    {int, _} = Integer.parse(index)
    updated = List.delete_at(list, int)

    case mode do
      :assoc -> Changeset.put_assoc(changeset, field_name, updated)
      _ -> Changeset.put_change(changeset, field_name, updated)
    end
  end

  defp default_label_fn(:assoc), do: fn s -> s.name end
  defp default_label_fn(_), do: &to_string/1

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
