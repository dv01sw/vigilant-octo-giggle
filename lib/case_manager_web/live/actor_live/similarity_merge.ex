defmodule CaseManagerWeb.ActorLive.SimilarityMerge do
  use CaseManagerWeb, :live_view

  alias CaseManager.Actors
  alias CaseManager.Actors.Actor

  @impl true
  def resource_module, do: Actor

  @impl true
  def mount(_params, _session, socket) do
    similar_pairs = Actors.find_similar_actors()

    {:ok,
     socket
     |> assign(:page_title, "Similar Actors")
     |> assign(:similar_pairs, similar_pairs)}
  end

  @impl true
  def handle_event("keep_left", %{"left" => left_id, "right" => right_id}, socket) do
    handle_merge(socket, left_id, right_id)
  end

  def handle_event("keep_right", %{"left" => left_id, "right" => right_id}, socket) do
    handle_merge(socket, right_id, left_id)
  end

  def handle_event("keep_both", _params, socket) do
    {:noreply,
     socket
     |> update(:similar_pairs, &tl/1)
     |> put_flash(:info, "Skipped - keeping both actors")}
  end

  defp handle_merge(socket, keep_id, remove_id) do
    with {:ok, keep_actor} <- fetch_actor(keep_id),
         {:ok, remove_actor} <- fetch_actor(remove_id),
         true <- can(socket.assigns.current_scope.user) |> merge?(keep_actor),
         true <- can(socket.assigns.current_scope.user) |> merge?(remove_actor),
         {:ok, _} <- Actors.merge_actors(remove_actor, keep_actor) do
      {:noreply,
       socket
       |> update(:similar_pairs, &tl/1)
       |> put_flash(:info, "Actors merged successfully")}
    else
      false ->
        action_not_allowed(socket, "tried unauthorized merge action on Actor")

      {:error, _, message, _} ->
        {:noreply,
         socket
         |> put_flash(:error, message || "Error merging actors")}

      {:error, message} ->
        {:noreply,
         socket
         |> put_flash(:error, message)}
    end
  end

  defp fetch_actor(id) do
    case Actors.get_actor(String.to_integer(id)) do
      nil -> {:error, "Actor not found"}
      actor -> {:ok, actor}
    end
  end

  defp render_actor_card(assigns) do
    ~H"""
    <div class="col-span-3">
      <div class="bg-gray-50 p-4 rounded-lg">
        <h4 class="font-medium">
          <.link href={~p"/actors/#{@actor.id}"}>
            {@actor.name}
            <%= if @actor.favorite do %>
              <span class="text-yellow-500">
                ★
                (Marked as favorite)
              </span>
            <% end %>
          </.link>
        </h4>

        <p class="text-sm text-gray-500">
          Type: {@actor.type}
        </p>
      </div>
    </div>
    """
  end

  @impl true
  def render(assigns) do
    first_pair = List.first(assigns.similar_pairs)
    assigns = assign(assigns, :first_pair, first_pair)

    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="space-y-8">
        <.header>
          Similar Actors
          <:subtitle>
            Review and merge similar actors to clean up the database
          </:subtitle>
          <:actions>
            <.link href={~p"/actors"}>
              <.button>Back to Actors</.button>
            </.link>
          </:actions>
        </.header>

        <%= if @similar_pairs == [] do %>
          <div class="text-center py-4">
            <h3 class="text-lg font-medium">No similar actors found</h3>
            <p class="mt-1 text-sm text-gray-500">All actors appear to be unique.</p>
          </div>
        <% else %>
          <div class="bg-white shadow sm:rounded-lg">
            <div class="px-4 py-5 sm:p-6">
              <h3 class="text-lg font-medium leading-6 text-gray-900">
                Similar Actor Pair ({length(@similar_pairs)} remaining)
              </h3>
              <div class="mt-6 grid grid-cols-7 gap-4">
                <.render_actor_card actor={@first_pair.left} />

                <div class="col-span-1 flex items-center justify-center flex-col">
                  <p class="text-sm text-gray-500">
                    {round(@first_pair.similarity * 100)}% similar
                  </p>
                </div>

                <.render_actor_card actor={@first_pair.right} />

                <div class="col-span-7 flex justify-center space-x-4 mt-4">
                  <.button
                    id="similarity-merge-keep-left"
                    phx-click="keep_left"
                    phx-value-left={@first_pair.left.id}
                    phx-value-right={@first_pair.right.id}
                  >
                    Keep Left
                  </.button>

                  <.button phx-click="keep_both" type="button">
                    Keep Both
                  </.button>

                  <.button
                    phx-click="keep_right"
                    phx-value-left={@first_pair.left.id}
                    phx-value-right={@first_pair.right.id}
                  >
                    Keep Right
                  </.button>
                </div>
              </div>
            </div>
          </div>
        <% end %>
      </div>
    </Layouts.app>
    """
  end
end
