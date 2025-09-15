defmodule CaseManager.LivePositionsService do
  use GenServer
  require Logger

  alias CaseManager.LivePositions
  alias CaseManager.LivePositions.ADSBPosition
  alias CaseManager.LivePositions.AISPosition
  alias CaseManager.LivePositionsRepo
  alias CaseManager.Repo
  alias CaseManager.GeoTools
  alias CaseManager.Actors.Actor
  import Ecto.Query, only: [from: 2]

  # 15 minutes in milliseconds
  @refresh_interval 15 * 60 * 1000

  # Client API

  def start_link(_) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  def safe_lookup(key) do
    case :ets.lookup(:live_positions, key) do
      [{^key, data}] -> data
      [] -> %{}
    end
  end

  def insert(key, data) do
    :ets.insert(:live_positions, {key, data})
  end

  def get_adsb_tracks do
    safe_lookup(:adsb_tracks) |> Map.values()
  end

  def get_ais_tracks do
    safe_lookup(:ais_tracks) |> Map.values()
  end

  def get_all_tracks do
    get_ais_tracks() ++ get_adsb_tracks()
  end

  # This has to be run inside the GenServer, as we init the ets as "protected"
  def clear_tracks do
    GenServer.call(__MODULE__, :clear_tracks)
  end

  # Server callbacks

  def init(_) do
    :ets.new(:live_positions, [:named_table, :set, :protected])
    Logger.info("LivePositionsService started")

    # Subscribe to position updates if EctoWatch is running
    case Process.whereis(EctoWatch) do
      nil ->
        Logger.warning("EctoWatch not running, skipping DB subscriptions")

      _pid ->
        Logger.info("Found EctoWatch process, subscribing to changes")
        EctoWatch.subscribe({ADSBPosition, :inserted})
        EctoWatch.subscribe({AISPosition, :inserted})
    end

    Phoenix.PubSub.subscribe(CaseManager.PubSub, "position_fetcher")

    # Initial state
    state = %{
      # Cache for ship data
      ships_cache: %{},
      last_refresh: nil
    }

    # Load initial data
    send(self(), :load_initial_data)

    # Schedule periodic refresh
    schedule_refresh()

    {:ok, state}
  end

  def handle_call(:clear_tracks, _from, _state) do
    :ets.delete(:live_positions, :ais_tracks)
    :ets.delete(:live_positions, :adsb_tracks)
    {:reply, :ok, %{ships_cache: %{}, last_refresh: nil}}
  end

  def handle_info(:load_initial_data, state) do
    Logger.info("Loading initial position data")
    {:noreply, load_tracks(state)}
  end

  def handle_info(:refresh_data, state) do
    Logger.info("Refreshing position data")
    # Schedule next refresh
    schedule_refresh()
    {:noreply, load_tracks(state)}
  end

  # Ignore DB updates from daily batches
  def handle_info(
        {{CaseManager.LivePositions.ADSBPosition, :inserted}, %{source_id: 0}},
        state
      ) do
    {:noreply, state}
  end

  # Ignore DB updates from daily batches
  def handle_info(
        {{CaseManager.LivePositions.ADSBPosition, :inserted}, %{source_id: 4}},
        state
      ) do
    {:noreply, state}
  end

  # Ignore DB updates from OpenSky (recently started to return low quality data)
  def handle_info(
        {{CaseManager.LivePositions.ADSBPosition, :inserted}, %{source_id: 1}},
        state
      ) do
    {:noreply, state}
  end

  end

  end

  def handle_info(
        {{CaseManager.LivePositions.ADSBPosition, :inserted},
         %{
           timestamp: timestamp,
           icao: icao,
           pos_geo: %{"coordinates" => [lon, lat]},
           course: course
         }},
        state
      ) do
    handle_adsb_position_from_db(lat, lon, timestamp, icao, state, course, false)
  end

  def handle_info(
        {{CaseManager.LivePositions.AISPosition, :inserted},
         %{
           inside_target_area: 1
         } = position},
        state
      ) do
    handle_ais_position_from_db(position, state)
  end

  def handle_info(
        {{CaseManager.LivePositions.AISPosition, :inserted}, _},
        state
      ) do
    {:noreply, state}
  end

  # Receive events from PositionFetcher and update ADSB tracks
  end

  # Catch-all for any other messages
  def handle_info(msg, state) do
    Logger.debug("Unhandled message in LivePositionsService: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private functions
  defp handle_ais_position_from_db(
         %{
           timestamp: ts,
           source_id: source_id,
           pos_geo: pos_geo,
           inside_target_area: 1,
           course: course
         },
         state
       ) do
    timestamp = parse_ts(ts)
    %{"coordinates" => [lon, lat]} = pos_geo

    # Get ship name from cache if available
    ship_name = get_ship_name_from_cache(state.ships_cache, source_id)

    state_tracks = safe_lookup(:ais_tracks)

    # Update the cached tracks with the new position
    updated_tracks =
      update_ais_track(
        state_tracks,
        source_id,
        ship_name,
        timestamp,
        lat,
        lon,
        course
      )

    insert(:ais_tracks, updated_tracks)

    # Broadcast the updated track
    broadcast_track_update(Map.get(updated_tracks, source_id))

    {:noreply, state}
  end

  end

  end

  def parse_ts(ts) when is_binary(ts) do
    case DateTime.from_iso8601(ts) do
      {:ok, dt, _offset} ->
        dt

      {:error, :missing_offset} ->
        {:ok, dt, _offset} = DateTime.from_iso8601(ts <> "Z")
        dt

      error ->
        Logger.error("Could not parse timestamp: #{inspect(ts)} #{inspect(error)}")
        nil
    end
  end

  def parse_ts(ts), do: ts

  defp load_tracks(state) do
    Logger.debug("Regular refresh starting")

    state
    |> load_adsb_and_update_state()
    |> load_ais_and_update_state()
    |> Map.put(:last_refresh, DateTime.utc_now())
  end

  end

  defp load_ais_and_update_state(state) do
    case load_ais_tracks() do
      {:ok, {ais_tracks_list, ships_cache}} ->
        ais_tracks =
          Enum.reduce(ais_tracks_list, %{}, fn track, acc ->
            Map.put(acc, track.ship_id, track)
          end)

        insert(:ais_tracks, ais_tracks)
        Logger.info("Loaded #{length(Map.values(ais_tracks))} AIS tracks")
        %{state | ships_cache: ships_cache}

      {:error, _} ->
        Logger.info("Failed to load AIS tracks, keeping existing state")
        state
    end
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh_data, @refresh_interval)
  end

  end

  end

  end

  end

  defp load_ais_tracks() do
    try do
      start_time = System.monotonic_time()

      positions = LivePositions.list_recent_ais_positions(1)
      db_time = System.monotonic_time() - start_time

      preload_time = System.monotonic_time() - start_time - db_time

      grouped = Enum.group_by(positions, & &1.source_id)
      group_time = System.monotonic_time() - start_time - db_time

      # Pre-fetch all ships
      ships_list =
        LivePositionsRepo.all(
          from s in CaseManager.LivePositions.AISShip,
            where: s.source == 1 and s.source_id in ^Map.keys(grouped)
        )

      # Fetch all NGO actors with matching MMSI
      mmsi_list = Enum.map(ships_list, &to_string(&1.mmsi))

      actors =
        Repo.all(
          from a in Actor,
            where: a.mmsi in ^mmsi_list and a.type == :ngo
        )

      actor_mmsi_map = Map.new(actors, &{&1.mmsi, &1})

      # Add favorite status to ships
      ships_list =
        Enum.map(ships_list, fn ship ->
          is_fav = Map.has_key?(actor_mmsi_map, to_string(ship.mmsi))

          case ship do
            %{favourite: _} -> %{ship | favourite: is_fav}
            _ -> Map.put(ship, :favourite, is_fav)
          end
        end)

      ships_map = Map.new(ships_list, &{&1.source_id, &1})

      {tracks, ships} =
        Enum.reduce(grouped, {[], ships_map}, fn {source_id, positions},
                                                 {tracks_acc, ships_acc} ->
          # Sort positions by timestamp and remove duplicates
          sorted_positions =
            positions
            |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
            |> Enum.uniq_by(& &1.timestamp)

          ship = Map.get(ships_acc, source_id)

          track = %{
            type: :ship,
            id: Map.get(ship || %{}, :name, "unknown"),
            ship_id: source_id,
            favourite: Map.get(ship || %{}, :favourite, false),
            positions: Enum.map(sorted_positions, &prepare_position/1)
          }

          {[track | tracks_acc], Map.put(ships_acc, source_id, ship)}
        end)

      process_time = System.monotonic_time() - start_time - db_time - group_time

      Logger.info("""
      AIS Positions timing:
      - DB query: #{db_time / 1_000_000} ms
      - Preloading: #{preload_time / 1_000_000} ms
      - Grouping: #{group_time / 1_000_000} ms
      - Processing: #{process_time / 1_000_000} ms
      Total: #{(System.monotonic_time() - start_time) / 1_000_000} ms
      """)

      {:ok, {tracks, ships}}
    rescue
      e ->
        Logger.error("Failed to get ais positions: #{inspect(e)}", context: e)
        {:error, :db_error}
    end
  end

  defp prepare_position(position) do
    [
      position.timestamp,
      position.pos_geo.coordinates |> elem(1),
      position.pos_geo.coordinates |> elem(0),
      position.course
    ]
  end

  defp exclude_inactive_tracks(tracks, active_cutoff) do
    Map.filter(tracks, fn {_id, track} ->
      case track.positions do
        [[ts | _] | _] -> DateTime.compare(ts, active_cutoff) != :lt
        _ -> false
      end
    end)
  end

  defp update_ais_track(tracks, ship_id, ship_name, timestamp, lat, lon, course) do
    display_name = ship_name || ship_id

    new_track =
      case Map.get(tracks, ship_id) do
        nil ->
          %{
            type: :ship,
            id: display_name,
            ship_id: ship_id,
            positions: [[timestamp, lat, lon, course]]
          }

        track ->
          # TODO: Add same ignore dupe handling as in ADSB
          updated_positions = [[timestamp, lat, lon, course] | track.positions]
          %{track | positions: updated_positions, id: display_name}
      end

    Map.put(tracks, ship_id, new_track)
  end

  defp get_ship_name_from_cache(ships_cache, source_id) do
    # Try to get from cache first
    case Map.get(ships_cache, source_id) do
      nil ->
        try do
          case LivePositionsRepo.get_by(CaseManager.LivePositions.AISShip, source_id: source_id) do
            nil ->
              source_id

            ship ->
              ship.name
          end
        rescue
          _ -> source_id
        end

      ship ->
        ship.name
    end
  end

  # Broadcast track updates to all connected clients
  defp broadcast_track_update(track) when is_map(track) do
    Phoenix.PubSub.broadcast(
      CaseManager.PubSub,
      "live_positions",
      {:track_update, track}
    )
  end

  # Broadcast single position updates so clients can insert into existing tracks
  defp broadcast_position_update(id, timestamp, lat, lon, type) do
    Phoenix.PubSub.broadcast(
      CaseManager.PubSub,
      "live_positions",
      {:position_update, %{id: id, timestamp: timestamp, lat: lat, lon: lon, type: type}}
    )
  end

  # Merges database and in-memory tracks, combining positions from both sources,
  # filtering out positions older than cutoff, removing duplicate timestamps,
  # and sorting by timestamp (latest on top).
  # Careful: Expensive operation. Don't call too frequently
  defp merge_tracks(db_tracks, state_tracks, history_cutoff) do
    all_ids = MapSet.union(MapSet.new(Map.keys(db_tracks)), MapSet.new(Map.keys(state_tracks)))

    Enum.reduce(all_ids, %{}, fn id, acc ->
      db_track = Map.get(db_tracks, id)
      mem_track = Map.get(state_tracks, id)

      {positions, new_map} =
        cond do
          db_track && mem_track ->
            {db_track.positions ++ mem_track.positions, db_track}

          db_track ->
            {db_track.positions, db_track}

          mem_track ->
            {mem_track.positions, mem_track}
        end

      filter_positions(
        positions,
        history_cutoff,
        acc,
        new_map
      )
    end)
  end

  @doc """
  Filters and sorts positions for a track.

  ## Parameters
    - positions: List of position data
    - cutoff: DateTime cutoff - positions older than this are filtered out
    - acc: Accumulator map for storing filtered tracks
    - track_map: Track metadata to associate with filtered positions

  ## Returns
    Map with track ID as key and track data with filtered positions as value
  """
  def filter_positions(positions, cutoff, acc, track_map) do
    positions =
      positions
      # ts is a DateTime
      |> Enum.filter(fn [ts | _] -> DateTime.compare(ts, cutoff) != :lt end)
      |> Enum.uniq_by(fn [ts | _] -> ts end)
      |> Enum.sort_by(fn [ts | _] -> ts end, {:desc, DateTime})

    if positions == [] do
      acc
    else
      Map.put(acc, track_map.id, %{track_map | positions: positions})
    end
  end

  end

  end

  end

  end

  end
end
