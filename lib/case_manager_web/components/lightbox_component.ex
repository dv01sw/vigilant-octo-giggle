defmodule CaseManagerWeb.LightboxComponent do
  use Phoenix.Component

  import CaseManagerWeb.CoreComponents

  attr :id, :string, required: true
  attr :items, :list, default: []

  def lightbox(assigns) do
    ~H"""
    <div :if={@items != []} id={@id} phx-hook="AttachmentLightbox" phx-update="ignore">
      <div
        data-lightbox-backdrop
        class="fixed inset-0 z-50 hidden items-center justify-center bg-black/80 p-4"
        aria-hidden="true"
      >
        <button
          type="button"
          data-lightbox-close
          class="absolute right-4 top-4 rounded-full bg-white/10 p-2 text-white transition hover:bg-white/20"
          aria-label="Close image viewer"
        >
          <.icon name="hero-x-mark" class="h-6 w-6" />
        </button>
        <button
          :if={multiple_items?(@items)}
          type="button"
          data-lightbox-prev
          class="absolute left-4 top-1/2 -translate-y-1/2 rounded-full bg-white/10 p-2 text-white transition hover:bg-white/20"
          aria-label="Previous image"
        >
          <.icon name="hero-chevron-left" class="h-6 w-6" />
        </button>
        <div class="mx-auto flex max-h-full w-full max-w-6xl flex-col items-center gap-3">
          <img
            data-lightbox-image
            src=""
            alt=""
            class="max-h-[85vh] w-auto max-w-full rounded-lg object-contain shadow-2xl"
          />
          <a
            data-lightbox-filename
            href="#"
            target="_blank"
            rel="noopener noreferrer"
            class="text-sm text-white/90 underline underline-offset-2 hover:text-white"
          >
          </a>
        </div>
        <button
          :if={multiple_items?(@items)}
          type="button"
          data-lightbox-next
          class="absolute right-4 top-1/2 -translate-y-1/2 rounded-full bg-white/10 p-2 text-white transition hover:bg-white/20"
          aria-label="Next image"
        >
          <.icon name="hero-chevron-right" class="h-6 w-6" />
        </button>
        <div
          :if={multiple_items?(@items)}
          data-lightbox-counter
          class="absolute bottom-4 left-1/2 -translate-x-1/2 rounded-full bg-black/40 px-3 py-1 text-xs font-medium text-white"
        >
        </div>
      </div>
    </div>
    """
  end

  defp multiple_items?(items), do: length(items) > 1
end
