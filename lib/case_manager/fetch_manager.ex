defmodule CaseManager.FetchManager do
  use GenServer

  require Logger

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, __MODULE__))
  end

  @impl true
  def init(_opts) do
    {:ok, %{}}
  end

  @impl true
  def handle_cast({:new_event, _event}, state) do
    Logger.info("FetchManager received a new event")

    # This would log any event into the DB, dont want this currently.
    # Convert the struct to a map before insertion
    # event_map =
    #   event
    #   |> Map.from_struct()

    # # Use Event.changeset/2 for insertion as before
    # case %Event{} |> Event.changeset(event_map) |> Repo.insert() |> broadcast(:event_created) do
    #   {:ok, _event_inserted} ->
    #     Logger.info("Event successfully inserted into the database")

    #   {:error, changeset} ->
    #     Logger.error("Failed to insert event", changeset.errors)
    # end

    {:noreply, state}
  end
end
