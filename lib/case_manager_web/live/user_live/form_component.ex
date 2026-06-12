defmodule CaseManagerWeb.UserLive.FormComponent do
  use CaseManagerWeb, :live_component

  alias CaseManager.Accounts

  @impl true
  def render(assigns) do
    ~H"""
    <div>
      <.header>
        {@title}
        <:subtitle>Use this form to manage user records in your database.</:subtitle>
      </.header>

      <.simple_form
        for={@form}
        id="user-form"
        phx-target={@myself}
        phx-change="validate"
        phx-submit="save"
      >
        <.input field={@form[:name]} type="text" label="Name" required />
        <.input field={@form[:email]} type="email" label="Email" required />
        <.input field={@form[:color]} type="color" label="Color" />
        <.input field={@form[:password]} type="password" label="New Password" />

        <.input
          field={@form[:role]}
          type="select"
          label="Role"
          options={Ecto.Enum.values(CaseManager.Accounts.User, :role)}
        />

        <.input
          field={@form[:permissions]}
          type="select"
          label="Permissions"
          prompt="No additional permissions"
          options={Ecto.Enum.values(CaseManager.Accounts.User, :permissions)}
          multiple
        />

        <:actions>
          <.button phx-disable-with="Saving...">Save</.button>
          <.button
            :if={@user.id && !Accounts.active?(@user)}
            type="button"
            phx-click="reactivate"
            phx-target={@myself}
            class="btn-secondary"
          >
            Reactivate
          </.button>
        </:actions>
      </.simple_form>
    </div>
    """
  end

  @impl true
  def update(%{user: user} = assigns, socket) do
    changeset = Accounts.change_admin_attrs(user)

    {:ok,
     socket
     |> assign(assigns)
     |> assign_form(changeset)}
  end

  @impl true
  def handle_event("reactivate", _params, socket) do
    case Accounts.update_last_login(socket.assigns.user) do
      {:ok, user} ->
        notify_parent({:saved, user})

        {:noreply,
         socket
         |> put_flash(:info, "User reactivated successfully")
         |> push_patch(to: socket.assigns.patch)}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Could not reactivate user")}
    end
  end

  @impl true
  def handle_event("validate", %{"user" => user_params}, socket) do
    changeset =
      socket.assigns.user
      |> Accounts.change_admin_attrs(user_params)
      |> Map.put(:action, :validate)

    {:noreply, assign_form(socket, changeset)}
  end

  def handle_event("save", %{"user" => user_params}, socket) do
    if socket.assigns.current_scope.user.role == :admin do
      save_user(socket, socket.assigns.action, user_params)
    else
      action_not_allowed(socket, "tried unauthorized save action on User")
    end
  end

  defp save_user(socket, :edit, user_params) do
    case Accounts.update_user_admin_attrs(socket.assigns.user, user_params) do
      {:ok, {user, _expired_tokens}} ->
        notify_parent({:saved, user})

        {:noreply,
         socket
         |> put_flash(:info, "User updated successfully")
         |> push_patch(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign_form(socket, changeset)}
    end
  end

  defp save_user(socket, :new, user_params) do
    case Accounts.admin_register_user(user_params) do
      {:ok, user} ->
        notify_parent({:saved, user})

        {:noreply,
         socket
         |> put_flash(:info, "User created successfully")
         |> push_patch(to: socket.assigns.patch)}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign_form(socket, changeset)}
    end
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    assign(socket, :form, to_form(changeset))
  end

  defp notify_parent(msg), do: send(self(), {__MODULE__, msg})
end
