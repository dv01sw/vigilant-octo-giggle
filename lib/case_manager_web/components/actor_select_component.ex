defmodule CaseManagerWeb.Components.ActorSelectComponent do
  use CaseManagerWeb, :live_component
  alias CaseManagerWeb.Components.SelectComponent

  def render(assigns) do
    ~H"""
    <div>
      <.live_component
        module={SelectComponent}
        id={@id}
        form={@form}
        field_name={@field_name}
        label={@label}
        placeholder={@placeholder}
        search_function={&CaseManager.Actors.search_actors/1}
        color_function={&get_color_for_actor/1}
        on_select={&handle_select/2}
        on_remove={&handle_remove/2}
      />
    </div>
    """
  end

  defp handle_select(socket, actor) do
    change = add_to_changeset(socket.assigns.form.source, socket.assigns.field_name, actor)

    send_update(CaseManagerWeb.CaseForm,
      id: socket.assigns.form.data.id || :new,
      form: to_form(change)
    )

    assign(socket, suggestions: [], selected_index: 0)
  end

  defp handle_remove(socket, index) do
    change = remove_from_changeset(socket.assigns.form.source, socket.assigns.field_name, index)

    send_update(CaseManagerWeb.CaseForm,
      id: socket.assigns.form.data.id || :new,
      form: to_form(change)
    )

    socket
  end

  defp add_to_changeset(changeset, field_name, actor) do
    actors = Ecto.Changeset.get_field(changeset, field_name, [])

    Ecto.Changeset.put_assoc(changeset, field_name, actors ++ [actor])
    |> Ecto.Changeset.change(%{:"new_#{field_name}" => ""})
  end

  defp remove_from_changeset(changeset, field_name, index) do
    actors = Ecto.Changeset.get_field(changeset, field_name, [])
    {int, _} = Integer.parse(index)
    updated_actors = List.delete_at(actors, int)
    Ecto.Changeset.put_assoc(changeset, field_name, updated_actors)
  end

  def get_color_for_actor(:ngo), do: :emerald
  def get_color_for_actor(:state), do: :orange
  def get_color_for_actor(:frontex), do: :red
  def get_color_for_actor(:merv), do: :yellow
  def get_color_for_actor(:fishing), do: :blue
  def get_color_for_actor(_type), do: :gray
end
