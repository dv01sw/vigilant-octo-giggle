defmodule CaseManagerWeb.TagLive.MergeComponent do
  use CaseManagerWeb, :live_component

  alias CaseManager.Tags

  def render(assigns) do
    ~H"""
    <div class="space-y-4">
      <.header>
        Merge Tag into {@tag.name}
      </.header>

      <.simple_form for={@form} phx-submit="merge" phx-target={@myself}>
        <div class="max-w-lg">
          <.input
            field={@form[:tag_ids]}
            type="select"
            label={"Select the tag which should be replaced by #{@tag.name}"}
            options={@tags_options}
            prompt="Tag to remove"
          />
        </div>

        <:actions>
          <.button
            type="submit"
            phx-disable-with="Merging..."
            data-confirm="Are you sure you want to merge these tags? This action cannot be undone."
          >
            Merge Selected Tags into {@tag.name}
          </.button>
        </:actions>
      </.simple_form>
    </div>
    """
  end

  def update(assigns, socket) do
    tags_options =
      Tags.list_tags()
      |> Enum.reject(&(&1.id == assigns.tag.id))
      |> Enum.sort_by(& &1.name)
      |> Enum.map(&{&1.name, &1.id})

    form = to_form(%{"tag_ids" => []})

    {:ok,
     socket
     |> assign(assigns)
     |> assign(:tags_options, tags_options)
     |> assign(:form, form)}
  end

  def handle_event("merge", %{"tag_ids" => tag_ids}, socket) do
    # Handle case where tag_ids is a single string instead of a list
    tag_ids = if is_binary(tag_ids), do: [tag_ids], else: tag_ids

    results =
      tag_ids
      |> Enum.map(&String.to_integer/1)
      |> Enum.reduce_while(:ok, fn from_id, _acc ->
        try do
          from_tag = Tags.get_tag!(from_id)

          case Tags.merge_tags(from_tag, socket.assigns.tag) do
            {:ok, _} -> {:cont, :ok}
            {:error, _, _, _} -> {:halt, :error}
          end
        rescue
          Ecto.NoResultsError -> {:halt, :not_found}
        end
      end)

    case results do
      :ok ->
        {:noreply,
         socket
         |> put_flash(:info, "Tags merged successfully")
         |> push_navigate(to: ~p"/tags/#{socket.assigns.tag.id}")}

      :not_found ->
        {:noreply,
         socket
         |> put_flash(:error, "Tag not found")
         |> push_patch(to: ~p"/tags/#{socket.assigns.tag}/show/merge")}

      :error ->
        {:noreply,
         socket
         |> put_flash(:error, "Error merging tags")
         |> push_patch(to: ~p"/tags/#{socket.assigns.tag}/show/merge")}
    end
  end
end
