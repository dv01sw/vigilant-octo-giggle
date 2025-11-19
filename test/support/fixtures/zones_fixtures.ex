defmodule CaseManager.ZonesFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `CaseManager.Zones` context.
  """

  @doc """
  Generate a zone.
  """
  def zone_fixture(attrs \\ %{}) do
    {:ok, zone} =
      attrs
      |> Enum.into(%{
        emails: "some emails",
        name: "some name",
        wkt_string: "SRID=4326;POLYGON((30.0 10.0,40.0 40.0,20.0 40.0,10.0 20.0,30.0 10.0))",
        active: true,
        type: :other
      })
      |> CaseManager.Zones.create_zone()

    zone
  end
end
