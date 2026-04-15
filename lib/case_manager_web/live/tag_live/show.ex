defmodule CaseManagerWeb.TagLive.Show do
  use CaseManagerWeb, :live_view

  alias CaseManager.Tags.Tag

  @impl true
  def resource_module, do: Tag

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => id}, _, socket) do
    tag = CaseManager.Tags.get_tag!(id)

    {:noreply,
     socket
     |> assign(:page_title, page_title(socket.assigns.live_action))
     |> assign(:tag, tag)}
  end

  defp page_title(:show), do: "Show Tag"
  defp page_title(:edit), do: "Edit Tag"
  defp page_title(:merge), do: "Merge Tags"
end
