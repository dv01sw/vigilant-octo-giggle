defmodule CaseManagerWeb.MailTemplateLive.Index do
  use CaseManagerWeb, :live_view

  alias CaseManager.MailTemplates
  alias CaseManager.MailTemplates.MailTemplate

  @impl true
  def resource_module, do: MailTemplate

  @impl true
  def mount(_params, _session, socket) do
    {:ok, stream(socket, :mail_templates, MailTemplates.list_mail_templates())}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :edit, %{"id" => id}) do
    socket
    |> assign(:page_title, "Edit Mail template")
    |> assign(:mail_template, MailTemplates.get_mail_template!(id))
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "New Mail template")
    |> assign(:mail_template, %MailTemplate{})
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "Listing Mail templates")
    |> assign(:mail_template, nil)
  end

  @impl true
  def handle_info(
        {CaseManagerWeb.MailTemplateLive.FormComponent, {:saved, mail_template}},
        socket
      ) do
    {:noreply, stream_insert(socket, :mail_templates, mail_template)}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    mail_template = MailTemplates.get_mail_template!(id)
    {:ok, _} = MailTemplates.delete_mail_template(mail_template)

    {:noreply, stream_delete(socket, :mail_templates, mail_template)}
  end
end
