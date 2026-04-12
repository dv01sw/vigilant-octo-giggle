defmodule CaseManagerWeb.UserLive.Profile do
  use CaseManagerWeb, :live_view

  import Ecto.Query

  alias CaseManager.Accounts
  alias CaseManager.Accounts.User

  @impl true
  def resource_module, do: User

  @impl true
  def base_query(%{
        subject: current_user,
        resource_module: resource_module
      }) do
    from r in resource_module, where: r.id == ^current_user.id
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div>
        <.header>
          Profile Settings
          <:subtitle>Manage your display name and identification color</:subtitle>
          <:actions>
            <.link href={~p"/users/settings"}>
              <.button>
                Security Settings
              </.button>
            </.link>
          </:actions>
        </.header>
      </div>

      <.form
        for={@generic_form}
        id="generic_form"
        phx-submit="update_generic"
        phx-change="validate_generic"
      >
        <.input field={@generic_form[:name]} type="text" label="Name" required />
        <.input field={@generic_form[:color]} type="color" label="Color" />
        <div>
          <.button phx-disable-with="Changing...">Save Changes</.button>
        </div>
      </.form>
    </Layouts.app>
    """
  end

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_scope.user
    generic_changeset = Accounts.change_generic_attrs(user)

    socket =
      socket
      |> assign(:generic_form, to_form(generic_changeset))

    {:ok, socket}
  end

  @impl true
  def handle_event("validate_generic", params, socket) do
    generic_form =
      socket.assigns.current_scope.user
      |> Accounts.change_generic_attrs(params["user"])
      |> Map.put(:action, :validate)
      |> to_form()

    {:noreply, assign(socket, generic_form: generic_form)}
  end

  def handle_event("update_generic", params, socket) do
    user = socket.assigns.current_scope.user

    case Accounts.update_user_generic_attrs(user, params["user"]) do
      {:ok, user} ->
        socket =
          socket
          |> put_flash(:info, "Profile updated successfully")
          |> assign(
            generic_form:
              user
              |> Accounts.change_generic_attrs(params["user"])
              |> to_form()
          )

        {:noreply, socket}

      {:error, changeset} ->
        {:noreply, assign(socket, generic_form: to_form(changeset))}
    end
  end
end
