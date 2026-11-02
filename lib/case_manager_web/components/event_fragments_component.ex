defmodule CaseManagerWeb.EventFragmentsComponent do
  use Phoenix.Component

  attr :fragments, :list, default: []
  attr :target, :string, required: true

  def event_fragments(assigns) do
    ~H"""
    <div
      :if={@fragments != []}
      id={"fragments-#{@target}"}
      phx-hook="InsertEventFragment"
      class="mt-2 flex flex-wrap gap-1.5"
    >
      <button
        :for={{fragment, index} <- Enum.with_index(@fragments)}
        id={"fragment-#{@target}-#{index}"}
        type="button"
        data-target={@target}
        data-fragment={fragment}
        class="badge badge-outline badge-primary h-auto cursor-pointer px-2 py-1 text-left text-xs leading-snug transition-colors hover:badge-primary focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary"
      >
        {fragment}
      </button>
    </div>
    """
  end
end
