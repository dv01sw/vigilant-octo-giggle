defmodule CaseManagerWeb.LiveMap.MapComponentTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias CaseManagerWeb.LiveMap.MapComponent

  describe "full_map/1" do
    test "renders the tracks loading indicator as client-owned DOM" do
      html = render_component(&MapComponent.full_map/1, %{case_positions: [], live_action: nil})

      indicator =
        html
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("#tracks-loading-indicator[phx-update='ignore']")

      assert Enum.count(indicator) == 1
      assert LazyHTML.text(indicator) =~ "Loading tracks..."
    end
  end
end
