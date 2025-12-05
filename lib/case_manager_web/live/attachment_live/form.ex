defmodule CaseManagerWeb.AttachmentLive.Form do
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
        {@page_title}
        <:subtitle>Use this form to manage attachment records in your database.</:subtitle>
      </.header>

      <.form for={@form} id="attachment-form" phx-change="validate" phx-submit="save">
        <.input field={@form[:path]} type="text" label="Path" />
        <footer>
          <.button phx-disable-with="Saving..." variant="primary">Save Attachment</.button>
          <.button navigate={return_path(@return_to, @attachment)}>Cancel</.button>
        </footer>
      </.form>
    </Layouts.app>
    """
  end

  @impl true
  def mount(params, _session, socket) do
    {:ok,
     socket
     |> assign(:return_to, return_to(params["return_to"]))
     |> apply_action(socket.assigns.live_action, params)}
  end

  defp return_to("show"), do: "show"
  defp return_to(_), do: "index"

  defp apply_action(socket, :edit, %{"id" => id}) do
    attachment = Attachments.get_attachment!(id)

    socket
    |> assign(:page_title, "Edit Attachment")
    |> assign(:attachment, attachment)
    |> assign(:form, to_form(Attachments.change_attachment(attachment)))
  end

  defp apply_action(socket, :new, _params) do
    attachment = %Attachment{}

    socket
    |> assign(:page_title, "New Attachment")
    |> assign(:attachment, attachment)
    |> assign(:form, to_form(Attachments.change_attachment(attachment)))
  end

  @impl true
  def handle_event("validate", %{"attachment" => attachment_params}, socket) do
    changeset = Attachments.change_attachment(socket.assigns.attachment, attachment_params)
    {:noreply, assign(socket, form: to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"attachment" => attachment_params}, socket) do
    save_attachment(socket, socket.assigns.live_action, attachment_params)
  end

  defp save_attachment(socket, :edit, attachment_params) do
    case Attachments.update_attachment(socket.assigns.attachment, attachment_params) do
      {:ok, attachment} ->
        {:noreply,
         socket
         |> put_flash(:info, "Attachment updated successfully")
         |> push_navigate(to: return_path(socket.assigns.return_to, attachment))}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp save_attachment(socket, :new, attachment_params) do
    case Attachments.create_attachment(attachment_params) do
      {:ok, attachment} ->
        {:noreply,
         socket
         |> put_flash(:info, "Attachment created successfully")
         |> push_navigate(to: return_path(socket.assigns.return_to, attachment))}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp return_path("index", _attachment), do: ~p"/attachment"
  defp return_path("show", attachment), do: ~p"/attachment/#{attachment}"
end
