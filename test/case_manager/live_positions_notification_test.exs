defmodule CaseManager.LivePositionsNotificationTest do
  use ExUnit.Case, async: false

  import Ecto.Query

  alias CaseManager.LivePositions.{ADSBPosition, AISPosition}
  alias CaseManager.LivePositionsRepo
  alias CaseManager.LivePositionsService
  alias CaseManager.Repo

  test "a committed insert reaches the service through EctoWatch" do
    repo_owner = Ecto.Adapters.SQL.Sandbox.start_owner!(Repo, shared: true)
    :ok = Ecto.Adapters.SQL.Sandbox.mode(LivePositionsRepo, :auto)

    icao = "WATCH#{System.unique_integer([:positive])}"

    on_exit(fn ->
      try do
        LivePositionsRepo.delete_all(from(p in ADSBPosition, where: p.icao == ^icao))
      after
        :ok = Ecto.Adapters.SQL.Sandbox.mode(LivePositionsRepo, :manual)
        Ecto.Adapters.SQL.Sandbox.stop_owner(repo_owner)
      end
    end)

    start_supervised!(
      {EctoWatch,
       repo: LivePositionsRepo,
       pub_sub: CaseManager.PubSub,
       watchers: [
         {ADSBPosition, :inserted,
          extra_columns: [:icao, :timestamp, :pos_geo, :source_id, :course]},
         {AISPosition, :inserted,
          extra_columns: [
            :mmsi,
            :source,
            :source_id,
            :timestamp,
            :pos_geo,
            :inside_target_area,
            :course
          ]}
       ]}
    )

    service_pid = start_supervised!(LivePositionsService)
    :sys.get_state(service_pid)
    Phoenix.PubSub.subscribe(CaseManager.PubSub, "live_positions")

    %ADSBPosition{
      icao: icao,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      source_id: 2,
      pos_geo: %Geo.Point{coordinates: {12.34, 56.78}, srid: 4326}
    }
    |> LivePositionsRepo.insert!()

    assert_receive {:track_update, %{id: ^icao, positions: [[_, 56.78, 12.34]]}}, 1_000
  end
end
