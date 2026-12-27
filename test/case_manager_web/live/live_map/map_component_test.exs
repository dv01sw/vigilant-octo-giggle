defmodule CaseManagerWeb.LiveMap.MapComponentTest do
  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias CaseManagerWeb.LiveMap.MapComponent

  describe "map/1" do
    test "can omit the map when it has no data and empty rendering is disabled" do
      html =
        render_component(&MapComponent.map/1, %{
          id: "optional-map",
          map_token: "test-token",
          case_positions: [],
          render_empty: false
        })

      document = LazyHTML.from_fragment(html)
      assert Enum.empty?(LazyHTML.query(document, "[phx-hook='Mapbox']"))
    end

    test "includes a plugin map tool's button and per-theme map data" do
      tool = CaseManager.Plugins.TestMapTool.descriptor()

      html =
        render_component(&MapComponent.map/1, %{
          id: "extended-map",
          map_token: "test-token",
          case_positions: [],
          tools: MapComponent.full_tools(),
          controls: MapComponent.full_controls(),
          map_tools: [tool]
        })

      document = LazyHTML.from_fragment(html)

      assert [encoded] =
               document
               |> LazyHTML.query("#extended-map")
               |> LazyHTML.attribute("data-map-extensions")

      assert [
               %{
                 "id" => "survey",
                 "source" => "survey-data",
                 "layers_light" => light,
                 "layers_dark" => dark
               }
             ] = JSON.decode!(encoded)

      assert light != dark
      assert Enum.any?(LazyHTML.query(document, "#extended-map-map-tool-survey-btn"))
    end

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

    test "renders the data freshness indicator only on the full live map" do
      full =
        render_component(&MapComponent.map/1, %{
          case_positions: [],
          map_token: "test-token",
          tools: MapComponent.full_tools(),
          controls: MapComponent.full_controls()
        })
        |> LazyHTML.from_fragment()

      indicator =
        LazyHTML.query(
          full,
          "#map-bottom-status > #map-sync-status[phx-update='ignore'][role='status'] + #coordinates-display"
        )

      assert Enum.count(indicator) == 1
      assert Enum.count(LazyHTML.query(full, "#map-sync-status [data-sync-dot]")) == 1
      assert Enum.count(LazyHTML.query(full, "#map-sync-status [data-sync-label]")) == 1
      assert LazyHTML.text(LazyHTML.query(full, "#map-sync-status")) =~ "PSN data:"

      read_only =
        render_component(&MapComponent.map/1, %{
          id: "monthly-cases-map",
          case_positions: [],
          map_token: "test-token",
          tools: MapComponent.read_only_tools(),
          controls: MapComponent.read_only_controls()
        })
        |> LazyHTML.from_fragment()

      assert Enum.empty?(LazyHTML.query(read_only, "#map-sync-status"))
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
      assert html =~ ~s(id="monthly-cases-map-right-side-menu")
      assert html =~ ~s(id="monthly-cases-map-base-layers-menu")
      assert html =~ "case_layers"
      assert html =~ "background_layers"
      refute html =~ ~s(id="add-marker-btn")
      refute html =~ ~s(id="playback-toggle-btn")
      refute html =~ ~s(id="import-export-btn")
    end

    test "serializes statistics datasets on the map element" do
      departure_counts = [
        %{
          place_id: 7,
          name: "Zuwara",
          country: "Libya",
          latitude: 32.934,
          longitude: 12.079,
          departure_count: 14
        }
      ]

      case_route_density = [
        %{latitude: 35.02, longitude: 12.04, case_count: 3}
      ]

      map =
        render_component(&MapComponent.map/1, %{
          id: "statistics-map",
          case_positions: [],
          departure_counts: departure_counts,
          case_route_density: case_route_density,
          render_empty: false,
          map_token: "test-token"
        })
        |> LazyHTML.from_fragment()
        |> LazyHTML.query("#statistics-map")

      assert [encoded_departure_counts] = LazyHTML.attribute(map, "data-departure-counts")
      assert [encoded_case_route_density] = LazyHTML.attribute(map, "data-case-route-density")

      assert JSON.decode!(encoded_departure_counts) ==
               JSON.decode!(JSON.encode!(departure_counts))

      assert JSON.decode!(encoded_case_route_density) ==
               JSON.decode!(JSON.encode!(case_route_density))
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
