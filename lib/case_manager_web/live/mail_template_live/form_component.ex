defmodule CaseManagerWeb.MailTemplateLive.FormComponent do
  use CaseManagerWeb, :live_component

  alias CaseManager.MailTemplates

  @impl true
  def render(assigns) do
    ~H"""
    <div>
      <.header class="mb-2">
        {@title}
        <:subtitle>
          Use this form to manage the Email Templates.<br /><br />
          The following variables can be used in Subject and Body:<br />
          &lbrace;DC_ID&rbrace;, &lbrace;AP_ID&rbrace;, &lbrace;DC_ID_SHORT&rbrace;, &lbrace;AP_ID_SHORT&rbrace;, &lbrace;LKP&rbrace;, &lbrace;TIMESTAMP&rbrace;, &lbrace;TIME&rbrace;, &lbrace;COG&rbrace;, &lbrace;SOG&rbrace;, &lbrace;BOAT_TYPE&rbrace;, &lbrace;POB&rbrace;, &lbrace;COLORS&rbrace;, &lbrace;ZONES&rbrace;, &lbrace;FIR&rbrace;, &lbrace;SRR&rbrace;
        </:subtitle>
      </.header>

      <.simple_form
        for={@form}
        id="mail_template-form"
        phx-target={@myself}
        phx-change="validate"
        phx-submit="save"
      >
        <.input field={@form[:name]} type="text" label="Name" />
        <.input field={@form[:priority]} type="number" label="Priority (0 = highest)" />
        <.input field={@form[:active]} type="checkbox" label="Active" />
        <.input field={@form[:subject]} type="text" label="Subject" />
        <.input field={@form[:body]} type="textarea" label="Body" class="h-96" />
        <:actions>
          <.button phx-disable-with="Saving...">Save Mail template</.button>
        </:actions>
      </.simple_form>
    </div>
    """
  end

  @impl true
  def update(%{mail_template: mail_template} = assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:form, fn ->
       to_form(MailTemplates.change_mail_template(mail_template))
     end)}
  end

  @impl true
  def handle_event("validate", %{"mail_template" => mail_template_params}, socket) do
    changeset =
      MailTemplates.change_mail_template(socket.assigns.mail_template, mail_template_params)

    {:noreply, assign(socket, form: to_form(changeset, action: :validate))}
  end

  def handle_event("save", %{"mail_template" => mail_template_params}, socket) do
    if can_save?(
         socket.assigns.current_scope.user,
         socket.assigns.action,
         CaseManager.MailTemplates.MailTemplate,
         socket.assigns.mail_template
       ) do
      save_mail_template(socket, socket.assigns.action, mail_template_params)
    else
      action_not_allowed(socket, "tried unauthorized save action on MailTemplate")
    end
  end

  defp save_mail_template(socket, :edit, mail_template_params) do
    case MailTemplates.update_mail_template(socket.assigns.mail_template, mail_template_params) do
      {:ok, mail_template} ->
        notify_parent({:saved, mail_template})

        {:noreply,
         socket
         |> put_flash(:info, "Mail template updated successfully")
         |> push_patch(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp save_mail_template(socket, :new, mail_template_params) do
    case MailTemplates.create_mail_template(mail_template_params) do
      {:ok, mail_template} ->
        notify_parent({:saved, mail_template})

        {:noreply,
         socket
         |> put_flash(:info, "Mail template created successfully")
         |> push_patch(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  defp notify_parent(msg), do: send(self(), {__MODULE__, msg})
end
