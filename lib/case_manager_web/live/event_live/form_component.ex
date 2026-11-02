defmodule CaseManagerWeb.EventLive.FormComponent do
  use CaseManagerWeb, :live_component
  import CaseManagerWeb.DynamicEventComponent
  require Logger
  alias CaseManager.Events
  alias CaseManager.EventTypes

  @impl true
  def render(assigns) do
    ~H"""
    <div>
      <.header>
        {@title}
        <:subtitle>Use this form to manage event records in your database.</:subtitle>
      </.header>

      <.simple_form
        for={@form}
        id="event-form"
        phx-target={@myself}
        phx-change="validate"
        phx-submit="save"
      >
        <.input field={@form[:type]} type="hidden" value={@event.type} />
        <.dynamic_event
          module={@form_module}
          function={@form_function}
          form={@form}
          metadata={@metadata}
          fragments={@fragments}
        />

        <:actions>
          <.button phx-disable-with="Saving...">Save Event</.button>
        </:actions>
      </.simple_form>
    </div>
    """
  end

  @impl true
  def update(%{event: event} = assigns, socket) do
    changeset = Events.change_event(event)

    {:ok,
     socket
     |> assign(assigns)
     |> assign_form(changeset)}
  end

  @impl true
  def handle_event("validate", %{"event" => event_params}, socket) do
    changeset =
      socket.assigns.event
      |> Events.change_event(prepare_params(socket, event_params))
      |> Map.put(:action, :validate)

    {:noreply, assign_form(socket, changeset)}
  end

  def handle_event("save", %{"event" => event_params}, socket) do
    if EventTypes.form(socket.assigns.event.type, socket.assigns.action) &&
         can_save?(
           socket.assigns.current_scope.user,
           socket.assigns.action,
           CaseManager.Events.Event,
           socket.assigns.event
         ) do
      save_event(socket, socket.assigns.action, prepare_params(socket, event_params))
    else
      action_not_allowed(socket, "tried unauthorized save action on Event")
    end
  end

  defp save_event(socket, :edit, event_params) do
    case Events.update_event(socket.assigns.event, event_params) do
      {:ok, event} ->
        notify_parent({:saved, event})

        {:noreply,
         socket
         |> put_flash(:info, "Event updated successfully")
         |> push_patch(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign_form(socket, changeset)}
    end
  end

  defp save_event(socket, :new, event_params) do
    case Events.create_event(event_params, socket.assigns.current_scope.user) do
      {:ok, event} ->
        notify_parent({:saved, event})

        {:noreply,
         socket
         |> put_flash(:info, "Event created successfully")
         |> push_patch(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign_form(socket, changeset)}
    end
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    type = Ecto.Changeset.get_field(changeset, :type)
    {form_module, form_function} = EventTypes.form(type, socket.assigns.action)

    socket
    |> assign(:form, to_form(changeset))
    |> assign(:form_module, form_module)
    |> assign(:form_function, form_function)
    |> assign(:metadata, Ecto.Changeset.get_field(changeset, :metadata) || %{})
    |> assign(:fragments, EventTypes.fragments(type))
  end

  defp prepare_params(socket, params) do
    type = socket.assigns.event.type

    params
    |> Map.put("type", type)
    |> then(&EventTypes.prepare_params(type, &1))
  end

  defp notify_parent(msg), do: send(self(), {__MODULE__, msg})
end
