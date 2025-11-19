defmodule CaseManagerWeb.MailTemplateLive.Show do
  use CaseManagerWeb, :live_view

  alias CaseManager.MailTemplates
  alias CaseManager.MailTemplates.MailTemplate

  @impl true
  def resource_module, do: MailTemplate

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def handle_params(%{"id" => id}, _, socket) do
    {:noreply,
     socket
     |> assign(:page_title, page_title(socket.assigns.live_action))
     |> assign(:mail_template, MailTemplates.get_mail_template!(id))}
  end

  defp page_title(:show), do: "Show Mail template"
  defp page_title(:edit), do: "Edit Mail template"
end
