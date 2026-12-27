defmodule CaseManager.SimplePositionTest do
  use ExUnit.Case, async: true

  alias CaseManager.SimplePosition

  test "casts coordinates and timestamp from imported position attributes" do
    changeset =
      SimplePosition.changeset(%SimplePosition{}, %{
        "lat_degree" => "35",
        "lat_minute" => "15",
        "lat_second" => "0",
        "lon_degree" => "12",
        "lon_minute" => "30",
        "lon_second" => "0",
        "timestamp" => "2025-01-02T03:04:05Z"
      })

    assert changeset.valid?
    assert Ecto.Changeset.get_field(changeset, :timestamp) == ~U[2025-01-02 03:04:05Z]
    assert Ecto.Changeset.get_field(changeset, :lat_minute) == 15.0
    assert Ecto.Changeset.get_field(changeset, :lon_minute) == 30.0
  end
end
