defmodule CaseManagerWeb.ActorLive.FormComponent do
  use CaseManagerWeb, :live_component

  alias CaseManager.Actors

  @impl true
  def render(assigns) do
    ~H"""
    <div>
      <.header>
        {@title}
        <:subtitle>Use this form to manage actor records in your database.</:subtitle>
      </.header>

      <.simple_form
        for={@form}
        id="actor-form"
        phx-target={@myself}
        phx-change="validate"
        phx-submit="save"
        class="mt-4"
      >
        <.input field={@form[:name]} type="text" label="Name" />
        <.input field={@form[:description]} type="textarea" label="Description" />
        <.input
          field={@form[:type]}
          type="select"
          label="Type"
          prompt="Choose a value"
          options={Ecto.Enum.values(CaseManager.Actors.Actor, :type)}
        />
        <.input
          field={@form[:favorite]}
          type="checkbox"
          label="Add the actor to the suggestions when editing cases"
        />
        <.input
          field={@form[:asset_of_interest]}
          type="checkbox"
          label="This actor is an asset of interest and should be tracked in AIS/ADSB"
        />
        <.input field={@form[:mmsi]} type="text" label="MMSI (Only for vessels)" />
        <.input field={@form[:icao]} type="text" label="ICAO (Only for aircraft)" />
        <.input field={@form[:call_signs]} type="textarea" label="Call Sign(s) " />
        <.input
          field={@form[:emails]}
          type="textarea"
          label="Emails address(es)"
        />
        <.input
          field={@form[:alternative_names]}
          type="textarea"
          label="Alternative Names (one per line)"
        />
        <:actions>
          <.button phx-disable-with="Saving...">Save Actor</.button>
        </:actions>
      </.simple_form>
    </div>
    """
  end

  @impl true
  def update(%{actor: actor} = assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:form, fn ->
       to_form(Actors.change_actor(actor))
     end)}
  end

  @impl true
  def handle_event("validate", %{"actor" => actor_params}, socket) do
    changeset = Actors.change_actor(socket.assigns.actor, actor_params)
    {:noreply, assign(socket, form: to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"actor" => actor_params}, socket) do
    if can_save?(
         socket.assigns.current_scope.user,
         socket.assigns.action,
         CaseManager.Actors.Actor,
         socket.assigns.actor
       ) do
      save_actor(socket, socket.assigns.action, actor_params)
    else
      action_not_allowed(socket, "tried unauthorized save action on Actor")
    end
  end

  defp save_actor(socket, :edit, actor_params) do
    case Actors.update_actor(socket.assigns.actor, actor_params) do
      {:ok, actor} ->
        notify_parent({:saved, actor})

        {:noreply,
         socket
         |> put_flash(:info, "Actor updated successfully")
         |> push_patch(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp save_actor(socket, :new, actor_params) do
    case Actors.create_actor(actor_params) do
      {:ok, actor} ->
        notify_parent({:saved, actor})

        {:noreply,
         socket
         |> put_flash(:info, "Actor created successfully")
         |> push_patch(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp notify_parent(msg), do: send(self(), {__MODULE__, msg})
end
