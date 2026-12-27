defmodule CaseManager.Plugins.TestRegistration do
  alias CaseManager.EventTypes.LogEntry
  alias CaseManagerWeb.CaseLive.Dashboard
  alias CaseManagerWeb.PageController

  def id, do: :test_registration
  def router_override, do: CaseManagerWeb.Router
  def error_renderer, do: CaseManagerWeb.ErrorHTML
  def event_types, do: [LogEntry]
  def live_positions_policy, do: CaseManager.LivePositionsService

  def datasources do
    [%{module: CaseManager.LivePositionsService, placement: :service}]
  end

  def live_routes do
    [%{path: "/plugin-dashboard", view: Dashboard, action: :index, auth: :regular}]
  end

  def controller_routes do
    [
      %{
        method: :get,
        path: "/plugin-page",
        controller: PageController,
        action: :index,
        auth: :regular_reduced
      }
    ]
  end

  def background_map_layers do
    [
      %{
        id: "test-boundary",
        source: "test-boundary-source",
        icon: "hero-map",
        title: "Test boundary",
        default_visible: false,
        data: %{"type" => "FeatureCollection", "features" => []},
        layers_light: [%{id: "test-line", type: "line", source: "test-boundary-source"}],
        layers_dark: [%{id: "test-line", type: "line", source: "test-boundary-source"}]
      }
    ]
  end

  def map_tools, do: [%{id: "test-tool"}]
end
