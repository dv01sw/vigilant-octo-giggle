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
        owner={@owner}
        allow_custom={true}
      />
    </div>
    """
  end

  def get_color_for_actor(%CaseManager.Actors.Actor{type: type}), do: get_color_for_actor(type)
  def get_color_for_actor(:ngo), do: :emerald
  def get_color_for_actor(:state), do: :orange
  def get_color_for_actor(:frontex), do: :red
  def get_color_for_actor(:merv), do: :yellow
  def get_color_for_actor(:fishing), do: :blue
  def get_color_for_actor(_type), do: :gray
end
