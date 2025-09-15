defmodule CaseManager.PositionsFixtures do
  import CaseManager.CasesFixtures

  @moduledoc """
  This module defines test helpers for creating
  entities via the `CaseManager.Positions` context.
  """

  @doc """
  Generate a position.
  """
  def position_fixture(attrs \\ %{}) do
    case = case_fixture()

    {:ok, position} =
      attrs
      |> Enum.into(%{
        altitude: "120.5",
        course: "120.5",
        heading: "120.5",
        id: Ecto.UUID.generate(),
        imported_from: "some imported_from",
        short_code: "120 30 00 / 120 30 00",
        source: "some source",
        speed: "10",
        timestamp: ~U[2024-07-04 16:34:00Z],
        case_id: case.id
      })
      |> CaseManager.Positions.create_position()

    position
  end
end
