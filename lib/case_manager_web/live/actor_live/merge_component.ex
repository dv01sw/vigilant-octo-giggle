defmodule CaseManagerWeb.ActorLive.MergeComponent do
  use CaseManagerWeb, :live_component

  alias CaseManager.Actors

  def render(assigns) do
    ~H"""
    <div class="space-y-4">
      <.header>
        Merge Actor into {@actor.name}
      </.header>

      <.simple_form for={@form} id="actor-merge-form" phx-submit="merge" phx-target={@myself}>
        <div class="max-w-lg">
          <.input
            field={@form[:actor_ids]}
            type="select"
            label={"Select the actor which should be replaced by #{@actor.name}"}
            options={@actors_options}
            prompt="Actor to remove"
          />
        </div>

        <:actions>
          <.button
            type="submit"
            phx-disable-with="Merging..."
            data-confirm="Are you sure you want to merge these actors? This action cannot be undone."
          >
            Merge Selected Actors into {@actor.name}
          </.button>
        </:actions>
      </.simple_form>
    </div>
    """
  end

  def update(assigns, socket) do
    actors_options =
      Actors.list_actors()
      |> Enum.reject(&(&1.id == assigns.actor.id))
      |> Enum.sort_by(& &1.name)
      |> Enum.map(&{&1.name, &1.id})

    form = to_form(%{"actor_ids" => []})

    {:ok,
     socket
     |> assign(assigns)
     |> assign(:actors_options, actors_options)
     |> assign(:form, form)}
  end

  def handle_event("merge", %{"actor_ids" => actor_ids}, socket) do
    if can(socket.assigns.current_scope.user) |> merge?(socket.assigns.actor) do
      merge_actors(socket, actor_ids)
    else
      action_not_allowed(socket, "tried unauthorized merge action on Actor")
    end
  end

  defp merge_actors(socket, actor_ids) do
    actor_ids = if is_binary(actor_ids), do: [actor_ids], else: actor_ids

    results =
      actor_ids
      |> Enum.map(&String.to_integer/1)
      |> Enum.reduce_while(:ok, fn from_id, _acc ->
        merge_actor(from_id, socket.assigns.actor)
      end)

    case results do
      :ok ->
        {:noreply,
         socket
         |> put_flash(:info, "Actors merged successfully")
         |> push_navigate(to: ~p"/actors/#{socket.assigns.actor.id}")}

      :not_found ->
        {:noreply,
         socket
         |> put_flash(:error, "Actor not found")
         |> push_patch(to: ~p"/actors/#{socket.assigns.actor}/show/merge")}

      {:error, message} ->
        form = to_form(%{"actor_ids" => ""}, errors: [actor_ids: {message, []}])
        {:noreply, assign(socket, :form, form)}

      :error ->
        {:noreply,
         socket
         |> put_flash(:error, "Error merging actors")
         |> push_patch(to: ~p"/actors/#{socket.assigns.actor}/show/merge")}
    end
  end

  defp merge_actor(from_id, into_actor) do
    from_actor = Actors.get_actor!(from_id)

    case Actors.merge_actors(from_actor, into_actor) do
      {:ok, _} -> {:cont, :ok}
      {:error, _} = error -> {:halt, error}
      {:error, _, _, _} -> {:halt, :error}
    end
  rescue
    Ecto.NoResultsError -> {:halt, :not_found}
  end
end
