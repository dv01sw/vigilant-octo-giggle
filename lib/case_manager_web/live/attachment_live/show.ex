defmodule CaseManagerWeb.AttachmentLive.Show do
  use CaseManagerWeb, :live_view

  alias CaseManager.Attachments
  alias CaseManager.Attachments.Attachment

  @impl true
  def resource_module, do: Attachment

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <.header>
        Attachment {@attachment.id}
        <:subtitle>This is a attachment record from your database.</:subtitle>
        <:actions>
          <.button navigate={~p"/attachment"}>
            <.icon name="hero-arrow-left" />
          </.button>
          <.button variant="primary" navigate={~p"/attachment/#{@attachment}/edit?return_to=show"}>
            <.icon name="hero-pencil-square" /> Edit attachment
          </.button>
        </:actions>
      </.header>

      <.list>
        <:item title="Path">{@attachment.path}</:item>
      </.list>
    </Layouts.app>
    """
  end

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Show Attachment")
     |> assign(:attachment, Attachments.get_attachment!(id))}
  end
end
