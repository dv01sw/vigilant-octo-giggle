defmodule CaseManager.Plugins.TestMapToolForm do
  use Phoenix.LiveComponent

  def render(assigns), do: ~H"<div id={@id}>Survey parameters</div>"
end
