defmodule CaseManager.LoggerCrashingGenServer do
  use GenServer

  def start, do: GenServer.start(__MODULE__, nil)

  @impl true
  def init(state), do: {:ok, state}

  @impl true
  def handle_info({:crash, _options}, _state), do: raise("intentional test crash")

  def handle_info({:dispatch, _client_ref, {body, :text}, _ref}, state) do
    Jason.decode!(body)
    {:noreply, state}
  end
end
