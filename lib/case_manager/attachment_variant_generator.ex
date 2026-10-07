defmodule CaseManager.AttachmentVariantGenerator do
  @moduledoc false

  use GenServer

  alias CaseManager.Uploads

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, __MODULE__))
  end

  @impl true
  def init(state) do
    :ok = Uploads.subscribe()
    {:ok, state}
  end

  @impl true
  def handle_info({:generate_attachment_variants, attachment_ids}, state)
      when is_list(attachment_ids) do
    Enum.each(attachment_ids, &Uploads.generate_variants_for_attachment/1)
    {:noreply, state}
  end

  def handle_info(_message, state), do: {:noreply, state}
end
