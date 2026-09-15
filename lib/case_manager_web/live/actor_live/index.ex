defmodule CaseManagerWeb.ActorLive.Index do
  use CaseManagerWeb, :live_view

  alias CaseManager.Actors
  alias CaseManager.Actors.Actor

  @impl true
  def resource_module, do: Actor

  @impl true
  def use_stream?(_socket), do: [reset: true, dom_id: &"actors-#{&1.id}"]

  @impl true
  def mount(_params, _session, socket) do
    {:ok, stream(socket, :loaded_resources, [])}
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

  defp apply_action(socket, :index, _params) do
    meta = Process.get(:flop_meta)

    if meta && meta.errors != [] do
      # Invalid parameters, reset
      push_navigate(socket, to: ~p"/actors")
    else
      socket
      |> assign(:meta, meta)
      |> assign(:page_title, "Listing Actors")
      |> assign(:actor, nil)
    end
  end

  @impl true
  def handle_info({CaseManagerWeb.ActorLive.FormComponent, {:saved, actor}}, socket) do
    {:noreply, stream_insert(socket, :loaded_resources, actor)}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    actor = Actors.get_actor!(id)

    if can(socket.assigns.current_scope.user) |> delete?(actor) do
      {:ok, _} = Actors.delete_actor(actor)

      {:noreply, stream_delete(socket, :loaded_resources, actor)}
    else
      action_not_allowed(socket, "tried unauthorized delete action on Actor")
    end
  end

  @impl true
  def handle_event("update-filter", params, socket) do
    params = Map.delete(params, "_target")
    {:noreply, push_patch(socket, to: ~p"/actors?#{params}")}
  end
end
