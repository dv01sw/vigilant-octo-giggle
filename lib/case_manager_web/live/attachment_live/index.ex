defmodule CaseManagerWeb.AttachmentLive.Index do
  use CaseManagerWeb, :live_view

  alias CaseManager.Attachments
  @impl true
  def resource_module, do: Attachments.Attachment

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <.header>
        Listing Attachment
        <:actions>
          <.button variant="primary" navigate={~p"/attachment/new"}>
            <.icon name="hero-plus" /> New Attachment
          </.button>
        </:actions>
      </.header>

      <.table
        id="attachment"
        rows={@streams.attachment_collection}
        row_click={fn {_id, attachment} -> JS.navigate(~p"/attachment/#{attachment}") end}
      >
        <:col :let={{_id, attachment}} label="Path">{attachment.path}</:col>
        <:action :let={{_id, attachment}}>
          <div class="sr-only">
            <.link navigate={~p"/attachment/#{attachment}"}>Show</.link>
          </div>
          <.link navigate={~p"/attachment/#{attachment}/edit"}>Edit</.link>
        </:action>
        <:action :let={{id, attachment}}>
          <.link
            phx-click={JS.push("delete", value: %{id: attachment.id}) |> hide("##{id}")}
            data-confirm="Are you sure?"
          >
            Delete
          </.link>
        </:action>
      </.table>
    </Layouts.app>
    """
  end

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Listing Attachment")
     |> stream(:attachment_collection, list_attachment())}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    attachment = Attachments.get_attachment!(id)
    {:ok, _} = Attachments.delete_attachment(attachment)

    {:noreply, stream_delete(socket, :attachment_collection, attachment)}
  end

  defp list_attachment() do
    Attachments.list_attachment()
  end
end
