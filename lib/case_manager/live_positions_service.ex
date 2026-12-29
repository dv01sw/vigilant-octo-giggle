defmodule CaseManager.LivePositionsService do
  @moduledoc """
  In-memory cache for ADS-B and AIS tracks.

  ## Architecture
  Uses two ETS tables for track access and spatial querying:

  1. `:live_tracks` (set): Maps Asset IDs to track maps.
     - Used for similarity matching and broadcasting.
     - Positions stored as `[ts, lat, lon]` lists for JSON compatibility.

  2. `:grid_index` (bag): Maps 4°x4° grid keys to Asset IDs.
     - Bag type makes inserts easy as duplicates are automatically handled.
     - Provides spatial lookups.
     - Rebuilt from `:live_tracks` during refreshes to remove culled data.
  """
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
  @iridium_id "IRIDIUM_SOURCE"

  defp position_policy, do: CaseManager.Plugins.live_positions_policy()

  # Client API
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def get_track_by_id(id) do
    if :ets.whereis(live_tracks_table()) != :undefined do
      get_track(id)
    end
  end

  def clear_tracks do
    GenServer.call(__MODULE__, :clear_tracks)
  end

  def get_adsb_tracks do
    get_all_tracks() |> Enum.filter(&(&1.type == :aircraft))
  end

  def get_ais_tracks do
    get_all_tracks() |> Enum.filter(&(&1.type == :ship))
  end

  defp live_tracks_table,
    do: :persistent_term.get({__MODULE__, :live_tracks_table}, :live_tracks)

  defp grid_index_table,
    do: :persistent_term.get({__MODULE__, :grid_index_table}, :grid_index)

  defp get_track(keys) when is_list(keys) do
    keys
    |> Enum.map(&get_track/1)
    |> Enum.reject(&is_nil/1)
  end

  defp get_track(key) do
    case :ets.lookup(live_tracks_table(), key) do
      [{^key, data}] -> data
      _ -> nil
    end
  end

  # First data, then key for chainability
  defp insert(data, key) do
    :ets.insert(live_tracks_table(), {key, data})
    data
  end

  defp delete(key) do
    :ets.delete(live_tracks_table(), key)
  end

  def get_grid_key(lat, lon) do
    lat_key = floor((lat + 90) / 4)
    lon_key = floor((lon + 180) / 4)
    "#{lat_key},#{lon_key}"
  end

  defp add_grid_keys_to_index(grid_keys, id) do
    Enum.each(grid_keys, fn grid_key ->
      :ets.insert(grid_index_table(), {grid_key, id})
    end)
  end

  defp add_to_grid_index(id, lat, lon) do
    grid_key = get_grid_key(lat, lon)
    :ets.insert(grid_index_table(), {grid_key, id})
  end

  def get_tracks_in_grid(grid_key) when is_binary(grid_key) do
    if :ets.whereis(live_tracks_table()) != :undefined do
      get_grid_members(grid_key)
      |> Enum.map(&get_track/1)
      |> Enum.reject(&is_nil/1)
    else
      []
    end
  end

  def get_tracks_in_grids(grids) when is_list(grids) do
    if :ets.whereis(live_tracks_table()) != :undefined do
      grids
      |> Enum.flat_map(&get_grid_members/1)
      |> Enum.uniq()
      |> Enum.map(&get_track/1)
      |> Enum.reject(&is_nil/1)
    else
      []
    end
  end

  defp get_grid_members(key) do
    :ets.lookup(grid_index_table(), key)
    |> Enum.map(fn {_k, value} -> value end)
    |> Enum.uniq()
  end

  defp get_grids_covered(positions) do
    positions
    |> Enum.map(fn [_, lat, lon | _] ->
      get_grid_key(lat, lon)
    end)
    |> Enum.uniq()
  end

  defp rebuild_grid_index do
    :ets.delete_all_objects(grid_index_table())

    :ets.foldl(
      fn {id, track}, acc ->
        get_grids_covered(track.positions) |> add_grid_keys_to_index(id)
        acc
      end,
      :ok,
      live_tracks_table()
    )
  end

  # Server callbacks
  def init(opts) do
    :ets.new(live_tracks_table(), [:named_table, :set, :protected])
    :ets.new(grid_index_table(), [:named_table, :bag, :protected])

    Logger.info(
      "LivePositionsService started using tables #{live_tracks_table()} and #{grid_index_table()}"
    )

    # Tests that deliver notifications directly can skip the DB subscriptions.
    if Keyword.get(opts, :subscribe_to_db?, true) do
      case Process.whereis(EctoWatch) do
        nil ->
          Logger.warning("EctoWatch not running, skipping DB subscriptions")

        _pid ->
          Logger.info("Found EctoWatch process, subscribing to changes")
          EctoWatch.subscribe({ADSBPosition, :inserted})
          EctoWatch.subscribe({AISPosition, :inserted})
      end
    end

    Phoenix.PubSub.subscribe(CaseManager.PubSub, "position_fetcher")

    # Initial state
    state = %{
      # Cache for ship data
      ships_cache: %{},
      snapshot_complete?: false
    }

    # Load initial data
    send(self(), :load_initial_data)

    # Schedule periodic refresh
    schedule_refresh()

    {:ok, state}
  end

  def handle_call(:clear_tracks, _from, state) do
    :ets.delete_all_objects(live_tracks_table())
    :ets.delete_all_objects(grid_index_table())
    {:reply, :ok, %{state | snapshot_complete?: false}}
  end

  def handle_call(:all_tracks_snapshot, _from, %{snapshot_complete?: true} = state) do
    {:reply, {:ok, get_all_tracks()}, state}
  end

  def handle_call(:all_tracks_snapshot, _from, state) do
    {:reply, {:error, :incomplete}, state}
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

  # # Ignore DB updates from OpenSky (recently started to return low quality data)
  # def handle_info(
  #       {{CaseManager.LivePositions.ADSBPosition, :inserted}, %{source_id: 1}},
  #       state
  #     ) do
  #   {:noreply, state}
  # end

  def handle_info(
        {{CaseManager.LivePositions.ADSBPosition, :inserted},
         %{
           timestamp: timestamp,
           icao: icao,
           pos_geo: %{"coordinates" => [lon, lat]},
           source_id: source_id
         }},
        state
      ) do
    handle_incoming_adsb_position(
      state,
      %{
        icao: icao,
        lat: lat,
        lon: lon,
        timestamp: parse_ts(timestamp)
      },
      source: :db,
      is_iridium: source_id == 5
    )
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

  # Receive events from the position fetcher plugins and update ADSB and AIS tracks
  def handle_info({:positions_fetched, positions}, state) do
    positions
    |> Enum.map(&process_fetched_position/1)
    |> broadcast_batch()

    {:noreply, state}
  end

  # Catch-all for any other messages
  def handle_info(msg, state) do
    Logger.debug("Unhandled message in LivePositionsService: #{inspect(msg)}")
    {:noreply, state}
  end

  defp process_incoming_adsb_position(new_position, opts) do
    is_iridium = Keyword.get(opts, :is_iridium, false)
    run_track_hook(%{mode: :history})

    result =
      nil
      |> retrieve_track(new_position.icao, is_iridium: is_iridium)
      |> add_position(new_position)
      |> store_track()

    event =
      new_position
      |> Map.put(:is_source, is_iridium)
      |> Map.put(:mode, :incoming)

    case run_track_hook(event) do
      nil -> result
      result -> {:new, result}
    end
  end

  defp process_fetched_position(%{icao: icao, lat: lat, lon: lon, timestamp: timestamp}) do
    process_incoming_adsb_position(
      %{icao: icao, lat: lat, lon: lon, timestamp: round(timestamp)},
      source: :feed,
      is_iridium: false
    )
  end

  defp process_fetched_position(
         %{source_id: source_id, lat: lat, lon: lon, timestamp: timestamp} = ship
       ) do
    name = if ship[:name] in [nil, ""], do: source_id, else: ship.name

    nil
    |> retrieve_track(source_id, type: :ship, name: name)
    |> add_position(%{lat: lat, lon: lon, timestamp: timestamp})
    |> store_track()
  end

  def handle_incoming_adsb_position(state, new_position, opts) do
    process_incoming_adsb_position(new_position, opts)
    |> broadcast()

    {:noreply, state}
  end

  defp broadcast_batch(results) do
    position_updates =
      Enum.reduce(results, [], fn
        {:update, track}, acc ->
          [timestamp, lat, lon] = hd(track.positions)
          grid_key = get_grid_key(lat, lon)

          [
            %{
              id: track.id,
              timestamp: timestamp,
              lat: lat,
              lon: lon,
              type: track.type,
              grid: grid_key
            }
            | acc
          ]

        {:new, track}, acc ->
          broadcast_track_update(track)
          acc

        {:skipped, _}, acc ->
          acc
      end)

    if position_updates != [], do: broadcast_positions_update(position_updates)
  end

  defp run_track_hook(event) do
    case position_policy() do
      nil ->
        nil

      policy ->
        event = Map.put(event, :source_track_id, @iridium_id)

        case policy.handle_event(event, track_access()) do
          :noop -> nil
          result -> result
        end
    end
  end

  defp track_access do
    %{
      lookup: &get_track/1,
      upsert: fn track -> insert(track, track.id) end,
      remove: fn id ->
        delete(id)
        :ets.match_delete(grid_index_table(), {:_, id})
      end,
      index: fn track ->
        get_grids_covered(track.positions) |> add_grid_keys_to_index(track.id)
      end
    }
  end

  defp get_metadata_for_icao(icao, is_iridium) do
    actor =
      Repo.all(from a in CaseManager.Actors.Actor, where: a.icao == ^icao)
      |> List.first() || %{}

    metadata =
      if is_iridium do
        %{type: :aircraft, id: @iridium_id, actor: "other", name: nil}
      else
        %{
          type: :aircraft,
          id: icao,
          actor: Map.get(actor, :type) || "other",
          name: Map.get(actor, :name)
        }
      end

    case position_policy() do
      nil -> metadata
      policy -> policy.decorate_track(metadata, %{source_track_id: @iridium_id})
    end
  end

  # There was no matching track. Just return the track or create one
  def retrieve_track(nil, id, opts) when is_list(opts) do
    type = Keyword.get(opts, :type, :aircraft)
    is_iridium = Keyword.get(opts, :is_iridium, false)
    key = if is_iridium, do: @iridium_id, else: id

    existing_track = get_track(key)
    new_or_update = if existing_track == nil, do: :new, else: :update

    track =
      existing_track ||
        if type == :ship do
          %{
            type: :ship,
            id: id,
            name: Keyword.get(opts, :name, id),
            positions: []
          }
        else
          get_metadata_for_icao(id, is_iridium)
        end

    {new_or_update, track}
  end

  # There was a match
  def retrieve_track(match, _id, _opts) do
    {:update, match}
  end

  # Add Position to track: Same lat/lon as last position — ignore
  def add_position(
        {_, %{positions: [[_prev_ts, lat, lon] | _]} = track},
        %{lat: lat, lon: lon}
      ) do
    {:skipped, track}
  end

  # Add Position to track: New timestamp equal to last one — ignore
  def add_position(
        {_, %{positions: [[prev_ts, _lat, _lon | _] | _]} = track},
        %{timestamp: timestamp}
      )
      when timestamp == prev_ts do
    {:skipped, track}
  end

  # Add Position to track: New timestamp older than last one — ignore but strip any trailing data
  def add_position(
        {_, %{positions: [[prev_ts, lat2, lon2 | _] | rest]} = track},
        %{timestamp: timestamp}
      )
      when timestamp < prev_ts do
    {:skipped, %{track | positions: [[prev_ts, lat2, lon2] | rest]}}
  end

  # Add Position to track: Valid new position — prepend
  def add_position(
        {new_or_update, %{positions: [[prev_ts, prev_lat, prev_lon | _] | rest]} = track},
        %{lat: lat, lon: lon, timestamp: timestamp}
      ) do
    {new_or_update,
     %{track | positions: [[timestamp, lat, lon], [prev_ts, prev_lat, prev_lon] | rest]}}
  end

  def add_position(
        {new_or_update, %{positions: positions} = track},
        %{lat: lat, lon: lon, timestamp: timestamp}
      ) do
    {new_or_update, %{track | positions: [[timestamp, lat, lon] | positions]}}
  end

  def add_position(
        {:new, track},
        %{lat: lat, lon: lon, timestamp: timestamp}
      ) do
    {:new, Map.put(track, :positions, [[timestamp, lat, lon]])}
  end

  defp store_track({:skipped, track}) do
    {:skipped, track}
  end

  defp store_track({new_or_update, track}) do
    [_, lat, lon] = hd(track.positions)
    add_to_grid_index(track.id, lat, lon)

    insert(track, track.id)

    {new_or_update, track}
  end

  defp broadcast({:skipped, _track}) do
    # nothing
  end

  defp broadcast({:new, track}) do
    broadcast_track_update(track)
  end

  defp broadcast({:update, track}) do
    [timestamp, lat, lon] = hd(track.positions)
    broadcast_position_update(track.id, timestamp, lat, lon, track.type)
  end

  # Private functions
  defp handle_ais_position_from_db(
         %{
           timestamp: ts,
           source_id: source_id,
           pos_geo: pos_geo,
           inside_target_area: 1
         },
         state
       ) do
    timestamp = parse_ts(ts)
    %{"coordinates" => [lon, lat]} = pos_geo

    # Get ship name from cache if available
    ship_name = get_ship_name_from_cache(source_id)
    display_name = ship_name || source_id

    # Use the unified ingestion pipeline
    {_new_or_update, track} =
      retrieve_track(nil, source_id, type: :ship, name: display_name)
      |> add_position(%{lat: lat, lon: lon, timestamp: timestamp})
      |> store_track()

    broadcast_track_update(track)

    {:noreply, state}
  end

  def parse_ts(ts) when is_binary(ts) do
    case DateTime.from_iso8601(ts) do
      {:ok, dt, _offset} ->
        dt
        |> DateTime.to_unix()

      {:error, :missing_offset} ->
        {:ok, dt, _offset} = DateTime.from_iso8601(ts <> "Z")

        dt
        |> DateTime.to_unix()

      error ->
        Logger.error("Could not parse timestamp: #{inspect(ts)} #{inspect(error)}")
        nil
    end
  end

  def parse_ts(ts), do: ts

  defp load_tracks(state) do
    Logger.debug("Regular refresh starting")

    adsb_result = load_and_insert_adsb()
    ais_result = load_and_insert_ais()

    rebuild_grid_index()

    log_track_stats()
    %{state | snapshot_complete?: adsb_result == :ok and ais_result == :ok}
  end

  # The initial load is queued in init/1. A call to the process waits until that
  # load has finished before returning a snapshot to a (re)connecting map.
  def get_all_tracks_snapshot do
    GenServer.call(__MODULE__, :all_tracks_snapshot, :infinity)
  catch
    :exit, _reason -> {:error, :unavailable}
  end

  def get_all_tracks do
    if :ets.whereis(live_tracks_table()) != :undefined do
      :ets.tab2list(live_tracks_table()) |> Enum.map(fn {_k, v} -> v end)
    else
      []
    end
  end

  defp log_track_stats do
    tracks = get_all_tracks()
    count = length(tracks)
    avg_points = calculate_avg_points(tracks)

    # Calculate cross-grid distribution breakdown
    distribution_counts =
      :ets.tab2list(grid_index_table())
      |> Enum.group_by(fn {_grid, id} -> id end)
      |> Enum.map(fn {_id, entries} -> length(entries) end)
      |> Enum.frequencies()

    breakdown_str =
      distribution_counts
      |> Enum.sort()
      |> Enum.map_join(", ", fn {grids, num} -> "#{grids} g: #{num}" end)

    multi_grid_count =
      distribution_counts
      |> Enum.reject(fn {grids, _num} -> grids <= 1 end)
      |> Enum.map(fn {_grids, num} -> num end)
      |> Enum.sum()

    Logger.info("""
    LivePositions Stats:
    - Tracks: #{count} (Avg points: #{Float.round(avg_points, 2)})
    - Grid distribution: #{multi_grid_count} tracks in >1 grid
    - Breakdown: #{breakdown_str}
    """)
  end

  defp calculate_avg_points([]), do: 0.0

  defp calculate_avg_points(tracks) do
    total_points = Enum.reduce(tracks, 0, fn track, acc -> acc + length(track.positions) end)
    total_points / length(tracks)
  end

  # TODO: Should we broadcast here?
  defp load_and_insert_adsb do
    cutoffs = %{
      adsb: LivePositions.active_cutoff_adsb() |> DateTime.to_unix(),
      other: LivePositions.active_cutoff_adsb_other() |> DateTime.to_unix(),
      ais: LivePositions.active_cutoff_ais() |> DateTime.to_unix()
    }

    history_cutoff = LivePositions.history_cutoff_adsb() |> DateTime.to_unix()

    case load_adsb_from_db() do
      {:ok, db_tracklist} ->
        db_tracks = Map.new(db_tracklist, &{&1.id, &1})

        # Merge regular tracks and remove old tracks before plugin processing.
        merge_and_insert_tracks(db_tracks, fn _track -> history_cutoff end, :aircraft)
        exclude_inactive_tracks(cutoffs)

        run_track_hook(%{mode: :history})

        Logger.info("Loaded #{length(Map.keys(db_tracks))} ADSB tracks")
        :ok

      {:error, _} = error ->
        Logger.info("Failed to load ADSB tracks, keeping existing state")
        error
    end
  end

  defp load_and_insert_ais do
    history_cutoffs = %{
      ngo: LivePositions.history_cutoff_ais_ngo() |> DateTime.to_unix(),
      other: LivePositions.history_cutoff_ais() |> DateTime.to_unix()
    }

    case load_ais_from_db() do
      {:ok, {ais_tracks_list, _ships_cache}} ->
        db_tracks = Map.new(ais_tracks_list, &{&1.id, &1})

        merge_and_insert_tracks(
          db_tracks,
          fn track ->
            if track.favourite, do: history_cutoffs.ngo, else: history_cutoffs.other
          end,
          :ship
        )

        Logger.info("Loaded #{length(ais_tracks_list)} AIS tracks")
        :ok

      {:error, _} = error ->
        Logger.info("Failed to load AIS tracks, keeping existing state")
        error
    end
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh_data, @refresh_interval)
  end

  defp load_adsb_from_db do
    try do
      start_time = System.monotonic_time()

      positions = LivePositions.list_recent_adsb_positions()
      db_time = System.monotonic_time() - start_time

      grouped = Enum.group_by(positions, &get_key_for_track/1)
      group_time = System.monotonic_time() - start_time - db_time

      result =
        Enum.map(grouped, fn {icao, positions} ->
          # Sort positions by timestamp and remove duplicates
          sorted_positions =
            positions
            |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
            |> Enum.uniq_by(& &1.timestamp)

          # Iridium Positions cant be found in the DB based by ICAO
          is_iridium = hd(positions).source_id == 5

          get_metadata_for_icao(icao, is_iridium)
          |> Map.put(:positions, Enum.map(sorted_positions, &prepare_position/1))
        end)

      process_time = System.monotonic_time() - start_time - db_time - group_time

      Logger.info("""
      ADSB positions timing:
      - DB query: #{db_time / 1_000_000} ms
      - Grouping: #{group_time / 1_000_000} ms
      - Processing: #{process_time / 1_000_000} ms
      Total: #{(System.monotonic_time() - start_time) / 1_000_000} ms
      """)

      {:ok, result}
    rescue
      e ->
        Logger.error("Failed to get ADSB positions: #{inspect(e)}", context: e)
        {:error, :db_error}
    end
  end

  defp get_key_for_track(%{source_id: 5}), do: @iridium_id

  defp get_key_for_track(%{icao: icao}), do: icao

  defp load_ais_from_db() do
    try do
      start_time = System.monotonic_time()

      positions = LivePositions.list_recent_ais_positions()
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
            name: Map.get(ship || %{}, :name, "unknown"),
            id: source_id,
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
      DateTime.to_unix(position.timestamp),
      position.pos_geo.coordinates |> elem(1),
      position.pos_geo.coordinates |> elem(0)
    ]
  end

  defp exclude_inactive_tracks(cutoffs) do
    :ets.foldl(
      fn {id, track}, acc ->
        cutoff = get_cutoff_time_for_track(track, cutoffs)

        active =
          case track.positions do
            [[ts | _] | _] -> ts > cutoff
            _ -> false
          end

        if !active, do: delete(id)
        acc
      end,
      [],
      live_tracks_table()
    )
  end

  defp get_cutoff_time_for_track(%{type: :ship}, %{ais: ais}), do: ais
  defp get_cutoff_time_for_track(%{actor: "other"}, %{other: other}), do: other
  defp get_cutoff_time_for_track(_track, %{adsb: adsb}), do: adsb

  defp get_ship_name_from_cache(source_id) do
    ship = get_track(source_id)

    case ship do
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

  # Broadcast track updates to all connected clients (via live_map_live)
  defp broadcast_track_update(track) when is_map(track) do
    Phoenix.PubSub.broadcast(
      CaseManager.PubSub,
      "live_positions",
      {:track_update, track}
    )
  end

  # Broadcast single position updates so clients can insert into existing tracks (via live_map_live)
  defp broadcast_position_update(id, timestamp, lat, lon, type) do
    grid_key = get_grid_key(lat, lon)

    Phoenix.PubSub.broadcast(
      CaseManager.PubSub,
      "live_positions",
      {:position_update,
       %{
         id: id,
         timestamp: timestamp,
         lat: lat,
         lon: lon,
         type: type,
         grid: grid_key
       }}
    )
  end

  # Broadcast multiple position updates in one batch
  defp broadcast_positions_update(updates) do
    Phoenix.PubSub.broadcast(
      CaseManager.PubSub,
      "live_positions",
      {:positions_update, updates}
    )
  end

  # Merges database and in-memory tracks, combining positions from both sources,
  # filtering out positions older than cutoff, removing duplicate timestamps,
  # and sorting by timestamp (latest on top).
  # Careful: Expensive operation. Don't call too frequently
  defp merge_and_insert_tracks(db_tracks, history_cutoff_for_track, type) do
    # Fetch track IDs currently in memory that match the specified type
    match_spec = [{{:"$1", %{type: type}}, [], [:"$1"]}]
    mem_ids = :ets.select(live_tracks_table(), match_spec)

    # Combine DB IDs and Memory IDs
    all_ids = Enum.uniq(Map.keys(db_tracks) ++ mem_ids)

    for id <- all_ids do
      db_track = Map.get(db_tracks, id)
      mem_track = get_track(id)

      {positions, new_map} =
        cond do
          db_track && mem_track ->
            {db_track.positions ++ mem_track.positions, db_track}

          db_track ->
            {db_track.positions, db_track}

          mem_track ->
            {mem_track.positions, mem_track}
        end

      filter_and_store_positions(
        positions,
        history_cutoff_for_track.(new_map),
        new_map
      )
    end
  end

  # Filters and sorts positions for a track.
  #
  # ## Parameters
  #   - positions: List of position data
  #   - cutoff: UNIX epoch seconds cutoff - positions older than this are filtered out
  #   - acc: Accumulator map for storing filtered tracks
  #   - track_map: Track metadata to associate with filtered positions
  #
  # ## Returns
  #   Map with track ID as key and track data with filtered positions as value
  def filter_and_store_positions(positions, cutoff, track_map) do
    positions =
      positions
      |> Enum.filter(fn [ts | _] -> ts >= cutoff end)
      |> Enum.uniq_by(fn [ts | _] -> ts end)
      |> Enum.sort_by(fn [ts | _] -> ts end, :desc)
      |> clean_positions()
      |> maybe_simplify_track(track_map)

    if positions == [] do
      delete(track_map.id)
    else
      insert(%{track_map | positions: positions}, track_map.id)
    end
  end

  defp maybe_simplify_track(positions, %{type: :aircraft}) do
    positions
    |> downsample_positions(10)
    |> simplify_straight_tracks(120)
  end

  defp maybe_simplify_track(positions, _), do: positions

  defp clean_positions(positions) do
    case position_policy() do
      nil -> positions
      policy -> policy.clean_positions(positions)
    end
  end

  defp downsample_positions(positions, seconds) do
    positions
    |> Enum.reduce([], &maybe_add_position(&1, &2, seconds))
    |> Enum.reverse()
  end

  defp maybe_add_position([ts, lat, lon], [], _seconds) do
    [[ts, lat, lon]]
  end

  defp maybe_add_position([ts, lat, lon], [[last_ts, _, _] | _] = acc, seconds) do
    if abs(last_ts - ts) >= seconds do
      [[ts, lat, lon] | acc]
    else
      acc
    end
  end

  defp simplify_straight_tracks(positions, max_interval) do
    do_simplify(positions, max_interval, nil)
  end

  defp do_simplify([anchor, candidate, next | rest], max_interval, last_original) do
    last_original = last_original || anchor

    # Times are in seconds (Unix timestamp)
    [t_anchor, lat_anchor, lon_anchor] = anchor
    [t_cand, lat_cand, lon_cand] = candidate
    [t_next, lat_next, lon_next] = next
    [t_last, _, _] = last_original

    # Check gaps
    # Note: positions are descending, so t_anchor > t_cand > t_next
    total_gap = t_anchor - t_next
    step_gap = t_last - t_cand

    # Check straightness
    b1 = GeoTools.calculate_bearing(lat_anchor, lon_anchor, lat_cand, lon_cand)
    b2 = GeoTools.calculate_bearing(lat_cand, lon_cand, lat_next, lon_next)

    angle_diff = abs(b1 - b2)
    angle_diff = if angle_diff > 180, do: 360 - angle_diff, else: angle_diff

    # Conditions:
    # 1. Total gap <= max_interval
    # 2. Step gap <= downsample_time (approx 12s, let's say 15s to be safe)
    # 3. Angle diff small (e.g. < 2 degrees)

    if total_gap <= max_interval and step_gap <= 15 and angle_diff < 2.0 do
      # Drop candidate
      # Recurse with same anchor, but candidate becomes last_original for the next step
      do_simplify([anchor, next | rest], max_interval, candidate)
    else
      # Keep candidate
      # Anchor moves to candidate
      [anchor | do_simplify([candidate, next | rest], max_interval, candidate)]
    end
  end

  defp do_simplify(rest, _max_interval, _last_original), do: rest
end
