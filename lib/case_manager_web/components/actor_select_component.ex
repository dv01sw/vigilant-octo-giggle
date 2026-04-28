defmodule CaseManagerWeb.Components.ActorSelectComponent do
  use CaseManagerWeb, :live_component

  alias CaseManager.Actors
  alias CaseManagerWeb.Components.SelectComponent

  def update(assigns, socket) do
    mode = Map.get(assigns, :mode, :assoc)

    assigns =
      assigns
      |> Map.put_new(:mode, mode)
      |> Map.put_new(:allow_custom, mode != :single)

    {:ok, assign(socket, assigns)}
  end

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
        search_function={&Actors.search_actors/1}
        color_function={&get_color_for_actor/1}
        mode={@mode}
        allow_custom={@allow_custom}
        label_fn={&actor_label/1}
        value_to_item_function={&actor_from_id/1}
      />
    </div>
    """
  end

  defp actor_label(%{name: name}), do: name
  defp actor_label(actor), do: to_string(actor)

  defp actor_from_id(nil), do: nil
  defp actor_from_id(""), do: nil
  defp actor_from_id(%Ecto.Association.NotLoaded{}), do: nil
  defp actor_from_id(id) when is_list(id), do: nil
  defp actor_from_id(id) when is_integer(id), do: Actors.get_actor(id)

  defp actor_from_id(id) do
    case Integer.parse(to_string(id)) do
      {int, ""} -> Actors.get_actor(int)
      _ -> nil
    end
  end

  def get_color_for_actor(%{type: type}), do: get_color_for_actor(type)
  def get_color_for_actor(:ngo), do: :emerald
  def get_color_for_actor(:state), do: :orange
  def get_color_for_actor(:frontex), do: :red
  def get_color_for_actor(:merv), do: :yellow
  def get_color_for_actor(:fishing), do: :blue
  def get_color_for_actor(_type), do: :gray
end
