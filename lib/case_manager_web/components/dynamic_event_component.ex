defmodule CaseManagerWeb.DynamicEventComponent do
  use Phoenix.Component

  attr :module, :atom, required: true
  attr :function, :atom, required: true
  attr :event, :map, default: nil
  attr :form, :any, default: nil
  attr :uploads, :any, default: nil
  attr :target, :any, default: nil
  attr :metadata, :map, default: %{}
  attr :fragments, :list, default: []

  def dynamic_event(assigns) do
    {module, assigns} = Map.pop(assigns, :module)
    {function, assigns} = Map.pop(assigns, :function)
    apply(module, function, [assigns])
  end
end
