defmodule CaseManager.LivePositionsFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `CaseManager.LivePositions` context.
  """

  @doc """
  Generate a adsb_position.
  """
  def adsb_position_fixture(attrs \\ %{}) do
    {:ok, adsb_position} =
      attrs
      |> Enum.into(%{
        altitude: 120.5,
        callsign: "some callsign",
        icao: "ICAO#{System.unique_integer([:positive])}",
        registration: "some registration",
        source_id: 42,
        timestamp: ~U[2025-05-08 11:19:00Z],
        pos_geo: %Geo.Point{coordinates: {0.0, 0.0}, srid: 4326}
      })
      |> CaseManager.LivePositions.create_adsb_position()

    adsb_position
  end

  @doc """
  Generate a adsb_asset.
  """
  def adsb_asset_fixture(attrs \\ %{}) do
    {:ok, adsb_asset} =
      attrs
      |> Enum.into(%{
        actor: "some actor",
        first_seen: ~D[2025-05-08],
        icao_code: "ICAO#{System.unique_integer([:positive])}",
        last_seen: ~D[2025-05-08],
        name: "some name",
        notes: "some notes",
        registration: "some registration"
      })
      |> CaseManager.LivePositions.create_adsb_asset()

    adsb_asset
  end

  @doc """
  Generate a ais_ship.
  """
  def ais_ship_fixture(attrs \\ %{}) do
    {:ok, ais_ship} =
      attrs
      |> Enum.into(%{
        mmsi: System.unique_integer([:positive]),
        source: 1,
        source_id: System.unique_integer([:positive]),
        name: "some name",
        type: 42
      })
      |> CaseManager.LivePositions.create_ais_ship()

    ais_ship
  end

  @doc """
  Generate a ais_position.
  """
  def ais_position_fixture(attrs \\ %{}) do
    {:ok, ais_position} =
      attrs
      |> Enum.into(%{
        mmsi: System.unique_integer([:positive]),
        source: 1,
        source_id: System.unique_integer([:positive]),
        timestamp: ~U[2025-05-08 12:13:00Z],
        pos_geo: %Geo.Point{coordinates: {0.0, 0.0}, srid: 4326},
        course: 42,
        heading: 42,
        speed: 42,
        status: 42
      })
      |> CaseManager.LivePositions.create_ais_position()

    ais_position
  end
end
