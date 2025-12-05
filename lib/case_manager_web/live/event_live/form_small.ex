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
        <section
          phx-drop-target={@uploads.attachments.ref}
          class="min-h-24 w-full phx-drop-target-active:border-primary-300 phx-drop-target-active:border-dashed rounded-md phx-drop-target-active:border-5"

        >
          <.input field={@form[:type]} type="hidden" value="log_entry" />
          <.input field={@form[:title]} type="hidden" value={@case.name} />
          <.input field={@form[:from]} type="hidden" value={@current_scope.user.name} />
          <.input field={@form[:cases]} type="hidden" value={@case.id} />
          <div class="shadow">
            <.input
              id="event_form_small_textarea"
              field={@form[:body]}
              type="textarea"
              class="textarea w-full mb-0 !rounded-b-none rounded-t-md"
              wrapper_class="flex-col-reverse !items-start !mb-0 p-0"
              placeholder={gettext("Add a new comment")}
            />

            <.live_file_input hidden upload={@uploads.attachments} />

            <section>
              <%!-- render each attachments entry --%>
              <article :for={entry <- @uploads.attachments.entries} class="upload-entry">
                <figure>
                  <.live_img_preview entry={entry} />
                  <figcaption>{entry.client_name}</figcaption>
                </figure>

                <%!-- entry.progress will update automatically for in-flight entries --%>
                <progress value={entry.progress} max="100">{entry.progress}% </progress>

                <%!-- a regular click event whose handler will invoke Phoenix.LiveView.cancel_upload/3 --%>
                <button
                  type="button"
                  phx-click="cancel-upload"
                  phx-value-ref={entry.ref}
                  aria-label="cancel"
                >
                  &times;
                </button>

                <%!-- Phoenix.Component.upload_errors/2 returns a list of error atoms --%>
                <p :for={err <- upload_errors(@uploads.attachments, entry)} class="alert alert-danger">
                  {error_to_string(err)}
                </p>
              </article>

              <%!-- Phoenix.Component.upload_errors/1 returns a list of error atoms --%>
              <p :for={err <- upload_errors(@uploads.attachments)} class="alert alert-danger">
                {error_to_string(err)}
              </p>
            </section>

            <markdown-toolbar
              for="event_form_small_textarea"
              class="flex !mt-0 items-center space-x-1 p-1 bg-gray-100 border-b border-x rounded-b-md"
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
              <upload-button>
                <label for={@uploads.attachments.ref}>
                  <.icon name="hero-paper-clip" class="h-5 w-5" />
                  <span class="sr-only">Add file</span>
                </label>
              </upload-button>
            </markdown-toolbar>
          </div>
        </section>
        <:actions>
          <.button
            phx-disable-with="Saving..."
            class="btn btn-primary !-mt-2 text-white !bg-indigo-600 rounded-md !hover:bg-indigo-500 ml-auto"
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
     |> assign_form(changeset)
     |> assign(:uploaded_files, [])
     |> allow_upload(:attachments, accept: ~w(.jpg .jpeg .png .pdf), max_entries: 2)}
  end

  @impl true
  def handle_event("validate", %{"event" => event_params}, socket) do
    changeset =
      socket.assigns.event
      |> Events.change_event(event_params)
      |> Map.put(:action, :validate)

    {:noreply, assign_form(socket, changeset)}
  end

  @impl true
  def handle_event("save", %{"event" => event_params}, socket) do
    if can(socket.assigns.current_scope.user) |> create?(CaseManager.Events.Event) do
      uploaded_files =
        consume_uploaded_entries(socket, :attachments, fn %{path: path}, _entry ->
          dest =
            Path.join(
              Application.app_dir(:case_manager, "priv/static/uploads"),
              Path.basename(path)
            )

          # You will need to create `priv/static/uploads` for `File.cp!/2` to work.
          File.cp!(path, dest)
          {:ok, ~p"/uploads/#{Path.basename(dest)}"}
        end)

      uploaded_params = Enum.map(uploaded_files, fn path -> %{path: path} end)
      event_params = Map.put(event_params, "attachments", uploaded_params)

      case Events.create_event(event_params) do
        {:ok, event} ->
          notify_parent({:saved, event})

          {
            :noreply,
            socket
            |> update(:uploaded_files, &(&1 ++ uploaded_files))
            |> put_flash(:info, "Comment created successfully")
            |> push_patch(to: ~p"/cases/#{event_params["cases"]}")
          }

        {:error, %Ecto.Changeset{} = changeset} ->
          {:noreply, assign_form(socket, changeset)}
      end
    else
      action_not_allowed(socket, "tried unauthorized save action on Event (FormSmall)")
    end
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    assign(socket, :form, to_form(changeset))
  end

  defp error_to_string(:too_large), do: "Too large"
  defp error_to_string(:not_accepted), do: "You have selected an unacceptable file type"
  defp error_to_string(:too_many_files), do: "You have selected too many files"

  defp notify_parent(msg), do: send(self(), {__MODULE__, msg})
end
