defmodule CaseManagerWeb.ActorHelpers do
  @moduledoc false

  def actor_badge_color(%{type: type}), do: actor_badge_color(type)
  def actor_badge_color(:ngo), do: :emerald
  def actor_badge_color(:state), do: :orange
  def actor_badge_color(:frontex), do: :red
  def actor_badge_color(:merv), do: :yellow
  def actor_badge_color(:fishing), do: :blue
  def actor_badge_color(_type), do: :gray
end
