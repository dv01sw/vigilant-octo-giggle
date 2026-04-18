defmodule CaseManagerWeb.PlaceLive.Index do
  use CaseManagerWeb, :live_view
  import Ecto.Query, warn: false

  alias CaseManager.Places
  alias CaseManager.Places.Place

  @impl true
  def resource_module, do: Place

  @impl true
  def use_stream?(_socket), do: [reset: true, dom_id: &"places-#{&1.id}"]

  @impl true
  def mount(_params, _session, socket) do
    {:ok, stream(socket, :loaded_resources, [])}
  end

  @impl true
  def finalize_query(query, _res_context) do
    query
    |> select([p], %{
      p
      | lon: fragment("ST_X(?::geometry)", p.pos_geo),
        lat: fragment("ST_Y(?::geometry)", p.pos_geo)
    })
    |> order_by([p], asc: p.name)
  end

  @impl true
  @spec handle_params(any(), any(), map()) :: {:noreply, map()}
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :edit, %{"id" => _id}) do
    socket
    |> assign(:page_title, "Edit Place")
    |> assign(:place, socket.assigns.loaded_resource)
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "New Place")
    |> assign(:place, %Place{})
  end

  defp apply_action(socket, :index, _params) do
    meta = Process.get(:flop_meta)

    if meta && meta.errors != [] do
      # Invalid parameters, reset
      push_navigate(socket, to: ~p"/places")
    else
      socket
      |> assign(:meta, meta)
      |> assign(:page_title, "Listing Places")
      |> assign(:place, nil)
    end
  end

  @impl true
  def handle_info({CaseManagerWeb.PlaceLive.FormComponent, {:saved, place}}, socket) do
    {:noreply, stream_insert(socket, :loaded_resources, place)}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    place = Places.get_place!(id)
    {:ok, _} = Places.delete_place(place)

    {:noreply, stream_delete(socket, :loaded_resources, place)}
  end

  @impl true
  def handle_event("update-filter", params, socket) do
    params = Map.delete(params, "_target")
    {:noreply, push_patch(socket, to: ~p"/places?#{params}")}
  end
end
