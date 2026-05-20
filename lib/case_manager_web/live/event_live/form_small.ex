defmodule CaseManagerWeb.EventLive.FormSmall do
  use CaseManagerWeb, :live_component

  alias CaseManager.Events
  alias CaseManager.Uploads

  @impl true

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
        <.input field={@form[:cases]} type="hidden" value={@case.id} />
        <.comment_composer
          form={@form}
          uploads={@uploads}
          target={@myself}
          textarea_id="event_form_small_textarea"
          placeholder={gettext("Add a new comment")}
        />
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
     |> maybe_allow_attachments_upload()}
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
        consume_uploaded_entries(socket, :attachments, fn meta, entry ->
          consume_attachment_entry(meta, entry)
        end)

      uploaded_params = Enum.map(uploaded_files, &Map.new(&1))
      event_params = Map.put(event_params, "attachments", uploaded_params)

      case Events.create_event(event_params, socket.assigns.current_scope.user) do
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

  @impl true
  def handle_event("cancel-upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :attachments, ref)}
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    assign(socket, :form, to_form(changeset))
  end

  defp maybe_allow_attachments_upload(socket) do
    if upload_allowed?(socket, :attachments) do
      socket
    else
      allow_attachments_upload(socket)
    end
  end

  defp allow_attachments_upload(socket) do
    opts = [accept: ~w(.jpg .jpeg .png .pdf), max_entries: 10]

    if CaseManager.Uploads.s3_enabled?() do
      allow_upload(socket, :attachments, Keyword.put(opts, :external, &presign_upload/2))
    else
      allow_upload(socket, :attachments, opts)
    end
  end

  defp upload_allowed?(socket, name) do
    match?(%{^name => _}, socket.assigns[:uploads] || %{})
  end

  defp presign_upload(entry, socket) do
    {:ok, meta} = Uploads.presign_put(entry)

    {:ok, Map.put(meta, :uploader, "S3"), socket}
  end

  defp consume_attachment_entry(%{key: key}, entry) do
    {:ok,
     Uploads.prepare_attachment_attrs(%{
       path: key,
       original_filename: entry.client_name,
       storage: :s3,
       content_type: MIME.from_path(key)
     })}
  end

  defp consume_attachment_entry(%{path: path}, entry) do
    Uploads.ensure_local_uploads_dir!()

    filename = "#{entry.uuid}#{Path.extname(entry.client_name)}"
    destination = Path.join(Uploads.local_uploads_dir(), filename)
    File.cp!(path, destination)

    {:ok,
     Uploads.prepare_attachment_attrs(%{
       path: Path.join("uploads", filename),
       original_filename: entry.client_name,
       storage: :local,
       content_type: entry.client_type || MIME.from_path(entry.client_name)
     })}
  end

  defp notify_parent(msg), do: send(self(), {__MODULE__, msg})
end
