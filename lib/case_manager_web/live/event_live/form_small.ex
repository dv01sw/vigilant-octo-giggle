defmodule CaseManagerWeb.EventLive.FormSmall do
  use CaseManagerWeb, :live_component

  alias CaseManager.Events
  require Logger

  @impl true

  # TODO Remove margin-top
  def render(assigns) do
    ~H"""
    <div>
      <.simple_form
        for={@form}
        id="event-form"
        phx-target={@myself}
        phx-change="validate"
        phx-submit="save"
      >
        <.input field={@form[:type]} type="hidden" value="log_entry" />
        <.input field={@form[:title]} type="hidden" value={@case.name} />
        <.input field={@form[:from]} type="hidden" value={@current_user.name} />
        <.input field={@form[:cases]} type="hidden" value={@case.id} />
        <div class="shadow rounded-md">
          <.input
            id="event_form_small_textarea"
            field={@form[:body]}
            type="textarea"
            class="mb-0 !rounded-b-none rounded-t-md"
            wrapper_class="flex-col-reverse !items-start"
            placeholder={gettext("Add a new comment")}
          />

          <markdown-toolbar
            for="event_form_small_textarea"
            class="flex !mt-0 items-center space-x-1 p-1 bg-base-200 border-b border-x rounded-b-md bg-clip-border border-input"
            style=""
          >
            <md-bold class="px-1 pt-0.5 pb-1 rounded hover:bg-gray-200">
              <.icon name="hero-bold" class="h-5 w-5" />
              <span class="sr-only">Bold</span>
            </md-bold>
            <md-italic class="px-1 pt-0.5 pb-1 rounded hover:bg-gray-200">
              <.icon name="hero-italic" class="h-5 w-5" />
              <span class="sr-only">Italic</span>
            </md-italic>
            <md-quote class="px-1 pt-0.5 pb-1 rounded hover:bg-gray-200">
              <.icon name="hero-chat-bubble-left-ellipsis" class="h-5 w-5" />
              <span class="sr-only">Quote</span>
            </md-quote>
            <md-code class="px-1 pt-0.5 pb-1 rounded hover:bg-gray-200">
              <.icon name="hero-code-bracket" class="h-5 w-5" />
              <span class="sr-only">Code</span>
            </md-code>
            <md-link class="px-1 pt-0.5 pb-1 rounded hover:bg-gray-200">
              <.icon name="hero-link" class="h-5 w-5" />
              <span class="sr-only">Link</span>
            </md-link>
            <md-strikethrough class="px-1 pt-0.5 pb-1 rounded hover:bg-gray-200">
              <.icon name="hero-strikethrough" class="h-5 w-5" />
              <span class="sr-only">Strikethrough</span>
            </md-strikethrough>
            <md-unordered-list class="px-1 pt-0.5 pb-1 rounded hover:bg-gray-200">
              <.icon name="hero-list-bullet" class="h-5 w-5" />
              <span class="sr-only">Unordered List</span>
            </md-unordered-list>
          </markdown-toolbar>
        </div>
        <:actions>
          <.button
            phx-disable-with="Saving..."
            class="!-mt-2 text-white !bg-indigo-600 rounded-md !hover:bg-indigo-500 ml-auto"
          >
            Submit
          </.button>
        </:actions>
      </.simple_form>
    </div>
    """
  end

  @impl true
  def update(%{event: event} = assigns, socket) do
    changeset = Events.change_event(event)

    {:ok,
     socket
     |> assign(assigns)
     |> assign_form(changeset)}
  end

  @impl true
  def handle_event("validate", %{"event" => event_params}, socket) do
    changeset =
      socket.assigns.event
      |> Events.change_event(event_params)
      |> Map.put(:action, :validate)

    {:noreply, assign_form(socket, changeset)}
  end

  def handle_event("save", %{"event" => event_params}, socket) do
    CaseManagerWeb.UserLive.Auth.run_if_user_can_write(socket, Events.Event, fn ->
      case Events.create_event(event_params) do
        {:ok, event} ->
          notify_parent({:saved, event})

          {
            :noreply,
            socket
            |> put_flash(:info, "Comment created successfully")
            |> push_patch(to: ~p"/cases/#{event_params["cases"]}")
          }

        {:error, %Ecto.Changeset{} = changeset} ->
          {:noreply, assign_form(socket, changeset)}
      end
    end)
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    assign(socket, :form, to_form(changeset))
  end

  defp notify_parent(msg), do: send(self(), {__MODULE__, msg})
end
