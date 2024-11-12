defmodule CaseManagerWeb.Components.ActorSelectComponent do
  use CaseManagerWeb, :live_component

  def render(assigns) do
    ~H"""
    <div class="flex flex-row items-baseline gap-4 break-inside-avoid  " phx-target={@myself}>
      <.label><%= @label %></.label>
      <div class="w-full">
        <div class="flex flex-wrap items-center gap-1">
          <.inputs_for :let={f} field={@form[@field_name]}>
            <.tag_badge color={get_color_for_actor(f[:type].value)}>
              <%= f[:name].value %>
              <:actions>
                <button
                  type="button"
                  phx-click="remove_actor"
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
          phx-keydown="actor_key"
          onkeydown="return (event.keyCode!=13);"
          phx-target={@myself}
        />
        <input type="hidden" name={"case[#{@field_name}_drop][]"} />

        <div>
          <%= for {suggestion, index} <- Enum.with_index(@actor_suggestions) do %>
            <div
              class={"suggestion #{if index == @selected_actor_index, do: "bg-indigo-200"} rounded-sm p-1"}
              phx-click="select_actor"
              phx-target={@myself}
              phx-value-index={index}
            >
              <%= suggestion.name %>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  def mount(socket) do
    {:ok, assign(socket, actor_suggestions: [], selected_actor_index: 0)}
  end

  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end

  def handle_event("actor_key", %{"key" => key, "value" => value}, socket) do
    case key do
      "ArrowDown" ->
        {:noreply, update_selected_actor_index(socket, 1)}

      "ArrowUp" ->
        {:noreply, update_selected_actor_index(socket, -1)}

      "Enter" ->
        name =
          get_actor_from_suggestions(socket, socket.assigns.selected_actor_index) ||
            %{name: value}

        {:noreply, assign_actor(socket, name)}

      _ ->
        actors = CaseManager.Actors.search_actors(value)
        {:noreply, assign(socket, actor_suggestions: actors, selected_actor_index: 0)}
    end
  end

  ## Hypothetical?
  def handle_event("actor_key", %{"key" => key}, socket) do
    handle_event("actor_key", %{"key" => key, "value" => ""}, socket)
  end

  def handle_event("remove_actor", %{"index" => index}, socket) do
    change =
      remove_actor_from_changeset(socket.assigns.form.source, socket.assigns.field_name, index)

    send_update(CaseManagerWeb.CaseForm,
      id: socket.assigns.form.data.id || :new,
      form: to_form(change)
    )

    {:noreply, socket}
  end

  def handle_event("select_actor", %{"index" => index}, socket) do
    {int, _} = Integer.parse(index)
    name = get_actor_from_suggestions(socket, int)
    {:noreply, assign_actor(socket, name)}
  end

  defp get_actor_from_suggestions(socket, index) do
    Enum.at(socket.assigns.actor_suggestions, index)
  end

  defp update_selected_actor_index(socket, direction) do
    update(
      socket,
      :selected_actor_index,
      &rem(
        &1 + direction + length(socket.assigns.actor_suggestions),
        length(socket.assigns.actor_suggestions)
      )
    )
  end

  defp assign_actor(socket, actor) do
    change = add_actor_to_changeset(socket.assigns.form.source, socket.assigns.field_name, actor)

    send_update(CaseManagerWeb.CaseForm,
      id: socket.assigns.form.data.id || :new,
      form: to_form(change)
    )

    assign(socket, actor_suggestions: [], selected_actor_index: 0)
  end

  defp add_actor_to_changeset(changeset, field_name, actor) do
    actors = Ecto.Changeset.get_field(changeset, field_name, [])

    Ecto.Changeset.put_assoc(changeset, field_name, actors ++ [actor])
    |> Ecto.Changeset.change(%{:"new_#{field_name}" => ""})
  end

  defp remove_actor_from_changeset(changeset, field_name, index) do
    actors = Ecto.Changeset.get_field(changeset, field_name, [])
    {int, _} = Integer.parse(index)
    updated_actors = List.delete_at(actors, int)
    Ecto.Changeset.put_assoc(changeset, field_name, updated_actors)
  end

  def get_color_for_actor(:ngo = _type), do: :emerald
  def get_color_for_actor(:state = _type), do: :red
  def get_color_for_actor(:frontex = _type), do: :red
  def get_color_for_actor(:merv = _type), do: :gray
  def get_color_for_actor(_type), do: :gray
end
