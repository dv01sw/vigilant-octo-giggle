defmodule CaseManagerWeb.CommentComposerComponent do
  use Phoenix.Component

  import CaseManagerWeb.CoreComponents
  import CaseManagerWeb.EventFragmentsComponent

  attr :form, :any, required: true
  attr :uploads, :any, required: true
  attr :target, :any, default: nil
  attr :textarea_id, :string, required: true
  attr :placeholder, :string, default: nil
  attr :fragments, :list, default: []

  def comment_composer(assigns) do
    ~H"""
    <section
      phx-drop-target={@uploads.attachments.ref}
      class="min-h-24 w-full rounded-md phx-drop-target-active:border-primary-300 phx-drop-target-active:border-dashed phx-drop-target-active:border-5"
    >
      <div class="overflow-hidden rounded-lg border border-base-300 bg-base-200 p-3 shadow transition-colors hover:bg-base-100">
        <.input
          id={@textarea_id}
          field={@form[:body]}
          type="textarea"
          class="textarea mb-0 w-full !rounded-b-none rounded-t-md"
          wrapper_class="!mb-0 flex-col-reverse !items-start p-0"
          placeholder={@placeholder}
        />

        <.live_file_input hidden upload={@uploads.attachments} />

        <section>
          <article :for={entry <- @uploads.attachments.entries} class="upload-entry">
            <figure>
              <.live_img_preview entry={entry} />
              <figcaption>{entry.client_name}</figcaption>
            </figure>

            <progress value={entry.progress} max="100">{entry.progress}% </progress>

            <button
              type="button"
              phx-target={@target}
              phx-click="cancel-upload"
              phx-value-ref={entry.ref}
              aria-label="cancel"
            >
              &times;
            </button>

            <p :for={err <- upload_errors(@uploads.attachments, entry)} class="alert alert-danger">
              {error_to_string(err)}
            </p>
          </article>

          <p :for={err <- upload_errors(@uploads.attachments)} class="alert alert-danger">
            {error_to_string(err)}
          </p>
        </section>

        <markdown-toolbar
          for={@textarea_id}
          class="flex !mt-0 items-center space-x-1 rounded-b-md border-b border-x bg-gray-100 p-1"
        >
          <md-bold class="rounded px-1 pb-1 pt-0.5 hover:bg-gray-200">
            <.icon name="hero-bold" class="h-5 w-5" />
            <span class="sr-only">Bold</span>
          </md-bold>
          <md-italic class="rounded px-1 pb-1 pt-0.5 hover:bg-gray-200">
            <.icon name="hero-italic" class="h-5 w-5" />
            <span class="sr-only">Italic</span>
          </md-italic>
          <md-quote class="rounded px-1 pb-1 pt-0.5 hover:bg-gray-200">
            <.icon name="hero-chat-bubble-left-ellipsis" class="h-5 w-5" />
            <span class="sr-only">Quote</span>
          </md-quote>
          <md-code class="rounded px-1 pb-1 pt-0.5 hover:bg-gray-200">
            <.icon name="hero-code-bracket" class="h-5 w-5" />
            <span class="sr-only">Code</span>
          </md-code>
          <md-link class="rounded px-1 pb-1 pt-0.5 hover:bg-gray-200">
            <.icon name="hero-link" class="h-5 w-5" />
            <span class="sr-only">Link</span>
          </md-link>
          <md-strikethrough class="rounded px-1 pb-1 pt-0.5 hover:bg-gray-200">
            <.icon name="hero-strikethrough" class="h-5 w-5" />
            <span class="sr-only">Strikethrough</span>
          </md-strikethrough>
          <md-unordered-list class="rounded px-1 pb-1 pt-0.5 hover:bg-gray-200">
            <.icon name="hero-list-bullet" class="h-5 w-5" />
            <span class="sr-only">Unordered List</span>
          </md-unordered-list>
          <upload-button>
            <label
              for={@uploads.attachments.ref}
              class="cursor-pointer rounded px-1 pb-1 pt-0.5 hover:bg-gray-200"
            >
              <.icon name="hero-paper-clip" class="h-5 w-5" />
              <span class="sr-only">Add file</span>
            </label>
          </upload-button>
        </markdown-toolbar>
        <.event_fragments fragments={@fragments} target={@textarea_id} />
      </div>
    </section>
    """
  end

  defp error_to_string(:too_large), do: "Too large"
  defp error_to_string(:not_accepted), do: "You have selected an unacceptable file type"
  defp error_to_string(:too_many_files), do: "You can upload up to 10 files"
  defp error_to_string(:external_client_failure), do: "Upload failed. Please try again."
end
