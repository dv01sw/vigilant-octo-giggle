defmodule CaseManager.EventTypes do
  @moduledoc "Event presentation and forms."

  alias CaseManagerWeb.EventCardBodies

  @types_dir Path.join(__DIR__, "event_types")
  @external_resource @types_dir
  @definition_paths Path.wildcard(Path.join([@types_dir, "*", "definition.ex"]))

  @type_modules Enum.map(@definition_paths, fn path ->
                  path
                  |> Path.dirname()
                  |> Path.basename()
                  |> Macro.camelize()
                  |> then(&Module.concat(__MODULE__, &1))
                end)

  @default %{
    icon: "hero-paper-airplane",
    color: :red,
    body: EventCardBodies.Generic,
    create_form: nil,
    new_form: nil,
    edit_form: nil,
    avatar?: true,
    label: nil,
    composer_order: nil,
    title: nil,
    prepare_params: nil,
    success_message: "Comment created successfully"
  }

  def registered_types(plugin_modules \\ CaseManager.Plugins.modules()),
    do: Map.keys(registry(plugin_modules))

  def get(type), do: Map.get(registry(), type, @default)
  def body(type), do: get(type).body
  def color(type), do: get(type).color

  def form(type, :new) do
    definition = get(type)
    definition.new_form || definition.create_form
  end

  def form(type, action), do: Map.get(get(type), form_key(action))
  def editable?(type), do: not is_nil(form(type, :edit))
  def composer?(type), do: not is_nil(get(type).composer_order)

  def fragments(type),
    do: Application.get_env(:case_manager, :event_fragments, %{}) |> Map.get(type, [])

  def avatar?(type), do: get(type).avatar?

  def create_options do
    registry()
    |> Enum.filter(fn {_type, definition} -> definition.composer_order end)
    |> Enum.sort_by(fn {_type, definition} -> definition.composer_order end)
    |> Enum.map(fn {type, definition} ->
      {type, definition.label, icon(%{type: type})}
    end)
  end

  def icon(%{type: type} = event), do: resolve(get(type).icon, event)

  def title(%{type: type} = event) do
    case get(type).title do
      nil -> default_title(event)
      callback -> resolve(callback, event)
    end
  end

  defp default_title(%{user: %{name: name}, title: title}) when is_binary(name) do
    case String.trim(name) do
      "" -> title
      trimmed_name -> trimmed_name
    end
  end

  defp default_title(event), do: event.title

  def prepare_params(type, params) do
    case get(type).prepare_params do
      nil -> params
      callback -> resolve(callback, params)
    end
  end

  def success_message(type), do: get(type).success_message

  defp resolve({module, function}, argument), do: apply(module, function, [argument])
  defp resolve(value, _argument), do: value

  defp form_key(:create), do: :create_form
  defp form_key(:edit), do: :edit_form

  defp registry(plugin_modules \\ CaseManager.Plugins.modules()) do
    Enum.reduce(@type_modules ++ CaseManager.Plugins.event_types(plugin_modules), %{}, fn module,
                                                                                          types ->
      type = module.type()

      if Map.has_key?(types, type) do
        raise ArgumentError, "duplicate event type: #{inspect(type)}"
      end

      Map.put(types, type, Map.merge(@default, module.definition()))
    end)
  end
end
