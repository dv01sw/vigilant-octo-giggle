defmodule CaseManagerWeb.EventLive.FormSmall do
  use CaseManagerWeb, :live_component

  import CaseManagerWeb.CommentComposerComponent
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

        <h3>
          {if @form[:type].value == "phone_call", do: "Add a phone call", else: "Add a comment"}
        </h3>

        <.input
          type="button_group"
          field={@form[:type]}
          options={[
            {"log_entry", "Log Entry", "hero-paper-airplane"},
            {"phone_call", "Phone Call", "hero-phone"}
          ]}
        />

        <.comment_composer
          :if={@form[:type].value == "log_entry"}
          form={@form}
          uploads={@uploads}
          target={@myself}
          textarea_id="event_form_small_textarea"
          placeholder={gettext("Add a new comment")}
        />
        <.phone_call_form
          :if={@form[:type].value == "phone_call"}
          metadata={@phone_call_metadata}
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

  attr :metadata, :map, required: true

  defp phone_call_form(assigns) do
    ~H"""
    <div id="phone-call-fields" class="rounded-lg border border-base-300 bg-base-100 p-4 sm:p-5">
      <div class="grid gap-x-4 sm:grid-cols-2">
        <.input
          id="phone-call-number"
          name="event[metadata][number]"
          type="tel"
          label="Number"
          value={Map.get(@metadata, "number")}
          placeholder="Phone number"
        />
        <fieldset id="phone-call-direction" class="fieldset mb-2">
          <legend class="label mb-1">Direction</legend>
          <div class="flex flex-wrap gap-4">
            <.input
              id="phone-call-direction-outgoing"
              name="event[metadata][direction]"
              type="radio"
              label="Outgoing"
              value="outgoing"
              checked={Map.get(@metadata, "direction") == "outgoing"}
            />
            <.input
              id="phone-call-direction-incoming"
              name="event[metadata][direction]"
              type="radio"
              label="Incoming"
              value="incoming"
              checked={Map.get(@metadata, "direction") == "incoming"}
            />
          </div>
        </fieldset>
      </div>
      <.input
        id="phone-call-timestamp"
        name="event[metadata][timestamp]"
        type="datetime-local"
        label="Timestamp"
        value={Map.get(@metadata, "timestamp")}
      />
      <.input
        id="phone-call-notes"
        name="event[metadata][notes]"
        type="textarea"
        label="Notes"
        value={Map.get(@metadata, "notes")}
        rows="3"
        placeholder="Add notes about the call"
      />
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
              if(event.type == "phone_call",
                do: "Phone call created successfully",
                else: "Comment created successfully"
              )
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

  defp assign_form(socket, %Ecto.Changeset{} = changeset) do
    socket
    |> assign(:form, to_form(changeset))
    |> assign(:phone_call_metadata, Ecto.Changeset.get_field(changeset, :metadata) || %{})
  end

  defp prepare_event_params(%{"type" => "phone_call"} = params) do
    notes = get_in(params, ["metadata", "notes"]) || ""
    Map.put(params, "body", if(String.trim(notes) == "", do: "Phone call", else: notes))
  end

  defp prepare_event_params(params), do: params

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
