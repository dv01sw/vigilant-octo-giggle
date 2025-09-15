defmodule Datasources.LivePositionsSupervisor do
  # Mandatory for protocol
  def event_type, do: ""
  def icon_class, do: ""
  def color, do: ""

  use Supervisor
  require Logger

  def start_link(args) do
    Supervisor.start_link(__MODULE__, args, name: __MODULE__)
  end

  @impl true
  def init(_args) do
    Logger.info("Starting Live Positions Supervisor")

    children = [
      {EctoWatch,
       repo: CaseManager.LivePositionsRepo,
       pub_sub: CaseManager.PubSub,
       validate_triggers?: false,
       watchers: [
         {CaseManager.LivePositions.AISPosition, :inserted,
          extra_columns: [
            :mmsi,
            :source,
            :source_id,
            :timestamp,
            :pos_geo,
            :inside_target_area,
            :course
          ]},
         {CaseManager.LivePositions.ADSBPosition, :inserted,
          extra_columns: [:icao, :timestamp, :pos_geo, :source_id, :course]}
       ]},
      CaseManager.LivePositionsService
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
