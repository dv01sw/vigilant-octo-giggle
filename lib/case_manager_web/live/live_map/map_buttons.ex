defmodule CaseManagerWeb.LiveMap.MapButtons do
  use Phoenix.Component

  attr :id, :string, required: true
  attr :patch_path, :string, default: nil
  attr :click, :any, default: nil
  attr :action, :atom, required: true
  attr :current_live_action, :atom, required: true
  attr :icon, :string, required: true
  attr :title, :string, required: true
  attr :size, :string, values: ["lg", "xl"], default: "lg"

  attr :active_class, :string,
    default: "bg-blue-600 hover:bg-blue-500 dark:bg-blue-600 dark:hover:bg-blue-500"

  attr :inactive_class, :string,
    default: "bg-gray-600 hover:bg-blue-500 dark:bg-gray-700 dark:hover:bg-gray-600"

  attr :class, :string, default: ""
  attr :rest, :global

  def round_button(%{patch_path: patch_path} = assigns) when not is_nil(patch_path) do
    ~H"""
    <.link patch={@patch_path} phx-click={@click} {@rest}>
      <button
        id={@id}
        phx-update="ignore"
        class={[
          "btn btn-circle text-white focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2",
          @class,
          size_class(@size),
          if(@current_live_action == @action, do: @active_class, else: @inactive_class)
        ]}
        title={@title}
        data-active-class={@active_class}
        data-inactive-class={@inactive_class}
      >
        <span class={"mdi " <> @icon}></span>
        <span class="sr-only">{@title}</span>
      </button>
    </.link>
    """
  end

  def round_button(assigns) do
    ~H"""
    <div phx-click={@click} class="cursor-pointer" {@rest}>
      <button
        id={@id}
        phx-update="ignore"
        class={[
          "btn btn-circle text-white focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2",
          @class,
          size_class(@size),
          if(@current_live_action == @action, do: @active_class, else: @inactive_class)
        ]}
        title={@title}
        data-active-class={@active_class}
        data-inactive-class={@inactive_class}
      >
        <span class={"mdi " <> @icon}></span>
        <span class="sr-only">{@title}</span>
      </button>
    </div>
    """
  end

  defp size_class("xl"), do: "btn-xl text-2xl"
  defp size_class("lg"), do: "btn-lg text-xl"

  attr :id, :string, required: true
  attr :icon, :string, required: true
  attr :title, :string, required: true
  attr :class, :string, default: ""
  attr :rest, :global

  def menu_button(assigns) do
    ~H"""
    <button
      id={@id}
      class={[
        "btn flex justify-start w-full bg-blue-100 hover:bg-gray-100 dark:bg-gray-700 dark:hover:bg-gray-600 dark:text-white px-3",
        @class
      ]}
      {@rest}
    >
      <span class={"mdi " <> @icon}></span>
      <span>{@title}</span>
    </button>
    """
  end
end
