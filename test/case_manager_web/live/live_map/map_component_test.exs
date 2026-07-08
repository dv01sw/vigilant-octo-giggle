defmodule CaseManagerWeb.LiveMap.MapComponentTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias CaseManagerWeb.LiveMap.MapComponent

  describe "map/1" do
    test "renders the tracks loading indicator as client-owned DOM" do
      html =
        render_component(&MapComponent.map/1, %{
          case_positions: [],
          live_action: nil,
          map_token: "test-token",
          tools: MapComponent.full_tools(),
          controls: MapComponent.full_controls()
        })

      indicator =
        html
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("#tracks-loading-indicator[phx-update='ignore']")

      assert Enum.count(indicator) == 1
      assert LazyHTML.text(indicator) =~ "Loading tracks..."
    end

    test "renders read-only maps without full live-map controls" do
      html =
        render_component(&MapComponent.map/1, %{
          id: "monthly-cases-map",
          case_positions: [],
          map_token: "test-token",
          tools: MapComponent.read_only_tools(),
          controls: MapComponent.read_only_controls()
        })

      assert html =~ ~s(id="monthly-cases-map")
      assert html =~ "case_layers"
      assert html =~ "background_layers"
      refute html =~ ~s(id="add-marker-btn")
      refute html =~ ~s(id="playback-toggle-btn")
      refute html =~ ~s(id="import-export-btn")
    end

    test "shows a placeholder without initializing Mapbox when the token is missing" do
      html =
        render_component(&MapComponent.map/1, %{
          id: "case-map",
          map_token: "",
          tools: MapComponent.full_tools(),
          controls: MapComponent.full_controls()
        })

      document = LazyHTML.from_fragment(html)
      placeholder = LazyHTML.query(document, "#case-map")

      assert LazyHTML.text(placeholder) =~ "API Key missing"
      assert Enum.empty?(LazyHTML.query(document, "[phx-hook='Mapbox']"))
      assert Enum.empty?(LazyHTML.query(document, "#tracks-loading-indicator"))
      assert Enum.empty?(LazyHTML.query(document, "#add-marker-btn"))
    end
  end
end
