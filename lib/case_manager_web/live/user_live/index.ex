defmodule CaseManagerWeb.UserLive.Index do
  use CaseManagerWeb, :live_view

  alias CaseManager.Accounts
  alias CaseManager.Accounts.User

  @impl true
  def resource_module, do: User

  @impl true
  def use_stream?(_socket), do: [dom_id: &"users-#{&1.id}"]

  @impl true
  def mount(_params, _session, socket) do
    {:ok, stream(socket, :loaded_resources, [])}
  end

  @impl true
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :edit, %{"id" => id}) do
    socket
    |> assign(:page_title, "Edit User")
    |> assign(:user, Accounts.get_user!(id))
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "New User")
    |> assign(:user, %User{})
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "Listing Users")
    |> assign(:user, nil)
  end

  @impl true
  def handle_info({CaseManagerWeb.UserLive.FormComponent, {:saved, user}}, socket) do
    {:noreply, stream_insert(socket, :loaded_resources, user)}
  end

  @impl true
  def handle_event("delete", %{"id" => id}, socket) do
    user = Accounts.get_user!(id)
    {:ok, {_user, expired_tokens}} = Accounts.delete_user(user)

    CaseManagerWeb.UserAuth.disconnect_sessions(expired_tokens)

    {:noreply, stream_delete(socket, :loaded_resources, user)}
  end
end
