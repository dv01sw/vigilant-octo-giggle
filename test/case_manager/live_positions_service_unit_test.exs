defmodule CaseManager.LivePositionsServiceUnitTest do
  use ExUnit.Case, async: true

  test "parse_ts handles invalid timestamps" do
    assert CaseManager.LivePositionsService.parse_ts("invalid") == nil

    assert CaseManager.LivePositionsService.parse_ts("2025-01-01T00:00:00") ==
             ~U[2025-01-01 00:00:00Z]
  end

  test "filter_positions removes old positions" do
    cutoff = DateTime.utc_now()
    old = DateTime.add(cutoff, -1, :hour)

    positions = [
      [DateTime.to_unix(cutoff), 0.0, 0.0, 0],
      [DateTime.to_unix(old), 0.0, 0.0, 0]
    ]

    result =
      CaseManager.LivePositionsService.filter_positions(positions, cutoff, %{}, %{
        id: "test",
        positions: []
      })

    assert length(result["test"].positions) == 1
  end

end
