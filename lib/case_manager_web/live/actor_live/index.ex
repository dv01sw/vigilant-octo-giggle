defmodule CaseManagerWeb.ActorLive.Index do
  use CaseManagerWeb, :live_view

  alias CaseManager.Actors
  alias CaseManager.Actors.Actor

  @impl true
  def resource_module, do: Actor

  @impl true
  def mount(_params, _session, socket) do
    {:ok, stream(socket, :actors, [])}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :edit, %{"id" => id}) do
    socket
    |> assign(:page_title, "Edit Actor")
    |> assign(:actor, Actors.get_actor!(id))
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "New Actor")
    |> assign(:actor, %Actor{})
  end

  defp apply_action(socket, :index, params) do
    case Actors.list_actors(params) do
      {:ok, {actors, meta}} ->
        socket
        |> assign(:meta, meta)
        |> stream(:actors, actors, reset: true)
        |> assign(:page_title, "Listing Actors")
        |> assign(:actor, nil)

      {:error, _meta} ->
        # This will reset invalid parameters. Alternatively, you can assign
        # only the meta and render the errors, or you can ignore the error
        # case entirely.
        push_navigate(socket, to: ~p"/events")
    end
  end

  @impl true
  def handle_info({CaseManagerWeb.ActorLive.FormComponent, {:saved, actor}}, socket) do
    {:noreply, stream_insert(socket, :actors, actor)}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    actor = Actors.get_actor!(id)
    {:ok, _} = Actors.delete_actor(actor)

    {:noreply, stream_delete(socket, :actors, actor)}
  end

  @impl true
  def handle_event("update-filter", params, socket) do
    params = Map.delete(params, "_target")
    {:noreply, push_patch(socket, to: ~p"/actors?#{params}")}
  end
end
