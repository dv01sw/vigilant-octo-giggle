defmodule CaseManagerWeb.UserLive.Login do
  use CaseManagerWeb, :live_view

  alias CaseManager.Accounts

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="mx-auto max-w-sm space-y-4">
        <div class="text-center">
          <.header>
            <p>Log in</p>
            <:subtitle>
              <%= if @current_scope do %>
                You need to reauthenticate to perform sensitive actions on your account.
              <% end %>
            </:subtitle>
          </.header>
        </div>

        <.form
          :if={@users_exist?}
          for={@form}
          id="login_form_password"
          action={~p"/users/log-in"}
          phx-submit="submit_password"
          phx-trigger-action={@trigger_submit}
        >
          <.input
            readonly={!!@current_scope}
            field={@form[:email]}
            type="email"
            label="Email"
            autocomplete="username"
            spellcheck="false"
            required
          />
          <.input
            field={@form[:password]}
            type="password"
            label="Password"
            autocomplete="current-password"
            spellcheck="false"
          />
          <.button class="btn btn-primary w-full" name={@form[:remember_me].name} value="true">
            Log in and stay logged in <span aria-hidden="true">→</span>
          </.button>
          <.button class="btn btn-primary btn-soft w-full mt-2">
            Log in only this time
          </.button>
        </.form>
        <div class="text-center mt-8">
          <.link
            href={~p"/users/reset-password"}
            class="text-sm font-semibold text-primary hover:underline"
          >
            Forgot your password?
          </.link>
        </div>
        <div
          :if={!@users_exist?}
          id="no-users-setup"
          class="rounded-md border border-base-300 bg-base-200/60 px-4 py-3 text-sm text-base-content/80"
        >
          No users are set up. Refer to the administration docs to set up users.
        </div>
      </div>
    </Layouts.app>
    """
  end

  @impl true
  def mount(_params, _session, socket) do
    email =
      Phoenix.Flash.get(socket.assigns.flash, :email) ||
        get_in(socket.assigns, [:current_scope, Access.key(:user), Access.key(:email)])

    form = to_form(%{"email" => email}, as: "user")

    {:ok,
     assign(socket, form: form, trigger_submit: false, users_exist?: Accounts.users_exist?())}
  end

  @impl true
  def handle_event("submit_password", _params, socket) do
    {:noreply, assign(socket, :trigger_submit, true)}
  end
end
