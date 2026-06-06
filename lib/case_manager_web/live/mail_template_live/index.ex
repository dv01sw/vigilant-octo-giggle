defmodule CaseManagerWeb.MailTemplateLive.Index do
  use CaseManagerWeb, :live_view

  alias CaseManager.MailTemplates
  alias CaseManager.MailTemplates.MailTemplate

  @impl true
  def resource_module, do: MailTemplate

  @impl true
  def use_stream?(_socket), do: [dom_id: &"loaded_resources-#{&1.id}"]

  @impl true
  def mount(_params, _session, socket) do
    {:ok, stream(socket, :loaded_resources, [])}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :edit, %{"id" => _id}) do
    socket
    |> assign(:page_title, "Edit Mail template")
    |> assign(:mail_template, socket.assigns.loaded_resource)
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
    {:noreply, stream_insert(socket, :loaded_resources, mail_template)}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    mail_template = MailTemplates.get_mail_template!(id)

    if can(socket.assigns.current_scope.user) |> delete?(mail_template) do
      {:ok, _} = MailTemplates.delete_mail_template(mail_template)

      {:noreply, stream_delete(socket, :loaded_resources, mail_template)}
    else
      action_not_allowed(socket, "tried unauthorized delete action on MailTemplate")
    end
  end
end
