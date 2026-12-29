defmodule CaseManagerWeb.EventLive.FormSmall do
  use CaseManagerWeb, :live_component

  import CaseManagerWeb.DynamicEventComponent
  alias CaseManager.EventTypes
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
        <.input field={@form[:title]} type="hidden" value={@case.name} />
        <.input field={@form[:cases]} type="hidden" value={@case.id} />

        <.input
          type="button_group"
          field={@form[:type]}
          wrapper_class="flex justify-center"
          options={EventTypes.create_options()}
          phx-change="validate"
          phx-target={@myself}
        />

        <.dynamic_event
          module={@form_module}
          function={@form_function}
          form={@form}
          uploads={@uploads}
          target={@myself}
          metadata={@metadata}
          fragments={@fragments}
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
      |> Events.change_event(prepare_event_params(event_params))
      |> Map.put(:action, :validate)

    {:noreply, assign_form(socket, changeset)}
  end

  @impl true
  def handle_event("save", %{"event" => event_params}, socket) do
    if can(socket.assigns.current_scope.user) |> create?(CaseManager.Events.Event) do
      socket = cancel_rejected_uploads(socket)

      uploaded_files =
        consume_uploaded_entries(socket, :attachments, fn meta, entry ->
          consume_attachment_entry(meta, entry)
        end)

      uploaded_params = Enum.map(uploaded_files, &Map.new(&1))

      event_params =
        event_params
        |> prepare_event_params()
        |> Map.put("attachments", uploaded_params)

      case Events.create_event(event_params, socket.assigns.current_scope.user) do
        {:ok, event} ->
          notify_parent({:saved, event})

          {
            :noreply,
            socket
            |> update(:uploaded_files, &(&1 ++ uploaded_files))
            |> put_flash(
              :info,
              EventTypes.success_message(event.type)
            )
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

  # Rejected entries never finish uploading, and consume_uploaded_entries/3
  # raises while any entry is unfinished, so drop them before saving.
  defp cancel_rejected_uploads(socket) do
    Enum.reduce(socket.assigns.uploads.attachments.entries, socket, fn
      %{valid?: false, ref: ref}, acc -> cancel_upload(acc, :attachments, ref)
      _entry, acc -> acc
    end)
  end

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    type = Ecto.Changeset.get_field(changeset, :type)
    {form_module, form_function} = EventTypes.form(type, :create)

    socket
    |> assign(:form, to_form(changeset))
    |> assign(:form_module, form_module)
    |> assign(:form_function, form_function)
    |> assign(:metadata, Ecto.Changeset.get_field(changeset, :metadata) || %{})
    |> assign(:fragments, EventTypes.fragments(type))
  end

  defp prepare_event_params(params) do
    type = Map.get(params, "type", "log_entry")
    type = if EventTypes.composer?(type), do: type, else: "log_entry"

    params
    |> Map.put("type", type)
    |> then(&EventTypes.prepare_params(type, &1))
  end

  defp maybe_allow_attachments_upload(socket) do
    if upload_allowed?(socket, :attachments) do
      socket
    else
      allow_attachments_upload(socket)
    end
  end

  # LiveView accepts an entry when *either* its client-sent MIME type or its
  # extension matches :accept, and the stored file is named after the
  # client's extension. Check the extension on the server as well.
  @attachment_extensions ~w(.jpg .jpeg .png .pdf)

  defp allow_attachments_upload(socket) do
    opts = [
      accept: @attachment_extensions,
      max_entries: 10,
      validator: &validate_attachment_extension/1
    ]

    if CaseManager.Uploads.s3_enabled?() do
      allow_upload(socket, :attachments, Keyword.put(opts, :external, &presign_upload/2))
    else
      allow_upload(socket, :attachments, opts)
    end
  end

  defp validate_attachment_extension(entry) do
    if attachment_extension(entry) in @attachment_extensions,
      do: :ok,
      else: {:error, :not_accepted}
  end

  defp attachment_extension(entry) do
    (entry.client_name || "") |> Path.extname() |> String.downcase(:ascii)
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
       content_type: MIME.from_path(filename)
     })}
  end

  defp notify_parent(msg), do: send(self(), {__MODULE__, msg})
end
