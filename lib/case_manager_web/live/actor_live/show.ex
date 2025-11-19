defmodule CaseManagerWeb.ActorLive.Show do
  use CaseManagerWeb, :live_view

  alias CaseManager.Actors
  alias CaseManager.Actors.Actor

  @impl true
  def resource_module, do: Actor

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => id}, _, socket) do
    actor = Actors.get_actor!(id) |> Actors.preload_cases()

    all_cases =
      Enum.concat([
        actor.cases_where_alerted,
        actor.cases_where_outcome,
        actor.cases_where_other,
        actor.cases_where_authorities,
        actor.cases_where_disembarked,
        actor.cases_where_assisted
      ])
      |> Enum.uniq_by(& &1.id)

    {:noreply,
     socket
     |> assign(:page_title, page_title(socket.assigns.live_action))
     |> assign(:actor, actor)
     |> assign(:all_cases, all_cases)
     |> assign(:merge_component_id, "merge-#{actor.id}")}
  end

  defp page_title(:show), do: "Show Actor"
  defp page_title(:edit), do: "Edit Actor"
  defp page_title(:merge), do: "Merge Actors"

  defp escape_id(id) do
    String.replace(id, "/", "")
  end
end
