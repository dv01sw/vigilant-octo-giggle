defmodule CaseManagerWeb.EventCardBodies.Generic do
  use CaseManagerWeb, :html

  attr :event, :map, required: true

  def body(assigns) do
    ~H"""
    <.markdown text={@event.body} />
    """
  end
end
