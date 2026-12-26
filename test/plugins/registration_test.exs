defmodule CaseManager.Plugins.RegistrationTest do
  use ExUnit.Case, async: true

  require CaseManager.Plugins, warn: false

  alias CaseManager.Plugins
  alias CaseManager.Plugins.TestConflictingRegistration
  alias CaseManager.Plugins.TestInvalidRegistration
  alias CaseManager.Plugins.TestRegistration

  test "live positions hook is optional when no plugin supplies it" do
    assert Plugins.live_positions_policy([]) == nil
  end

  test "router override is optional and duplicate providers fail" do
    assert Plugins.router_override([]) == nil
    assert Plugins.error_renderer([]) == nil

    assert_raise ArgumentError, ~r/multiple plugin router overrides/, fn ->
      Plugins.router_override([
        CaseManager.Plugins.TestRouterOverrideA,
        CaseManager.Plugins.TestRouterOverrideB
      ])
    end
  end

  test "builds a registry from plugin identifiers" do
    assert Plugins.registry([TestRegistration]) == %{test_registration: TestRegistration}
  end

  test "loads event types and datasource declarations" do
    assert Plugins.event_types([TestRegistration]) == TestRegistration.event_types()

    assert Plugins.datasources([TestRegistration]) == %{
             CaseManager.LivePositionsService => :service
           }
  end

  test "only returns routes for the requested authorization group" do
    assert [%{path: "/plugin-dashboard"}] = Plugins.live_routes(:regular, [TestRegistration])
    assert Plugins.live_routes(:admin, [TestRegistration]) == []

    assert [%{path: "/plugin-page"}] =
             Plugins.controller_routes(:regular_reduced, [TestRegistration])

    assert Plugins.controller_routes(:regular, [TestRegistration]) == []
  end

  test "loads map layers with their source and theme definitions" do
    assert [layer] = Plugins.background_map_layers([TestRegistration])
    assert layer.id == "test-boundary"
    assert layer.source == "test-boundary-source"
    assert layer.layers_light == layer.layers_dark
  end

  test "rejects duplicate map layer identifiers" do
    assert_raise ArgumentError, ~r/conflicting plugin background map layers/, fn ->
      Plugins.background_map_layers([TestRegistration, TestConflictingRegistration])
    end
  end

  test "loads the router, error renderer, and live positions hooks" do
    assert Plugins.router_override([TestRegistration]) == CaseManagerWeb.Router
    assert Plugins.error_renderer([TestRegistration]) == CaseManagerWeb.ErrorHTML
    assert Plugins.live_positions_policy([TestRegistration]) == CaseManager.LivePositionsService
  end

  test "rejects multiple live positions policies" do
    assert_raise ArgumentError, ~r/multiple plugin live positions policies/, fn ->
      Plugins.live_positions_policy([TestRegistration, TestConflictingRegistration])
    end
  end

  test "checks runtime datasource placement against plugin declarations" do
    service = CaseManager.LivePositionsService

    assert Plugins.validate_datasource_configs!([{service, []}], [Task], [TestRegistration]) ==
             :ok

    assert_raise ArgumentError, ~r/belongs in :service configs/, fn ->
      Plugins.validate_datasource_configs!([], [service], [TestRegistration])
    end
  end

  test "rejects duplicate registrations and declarations" do
    assert_raise ArgumentError, ~r/duplicate plugin id/, fn ->
      Plugins.registry([TestRegistration, TestRegistration])
    end

    plugins = [TestRegistration, TestConflictingRegistration]

    assert_raise ArgumentError, ~r/duplicate plugin datasource/, fn ->
      Plugins.datasources(plugins)
    end

    assert_raise ArgumentError, ~r/duplicate plugin route/, fn ->
      Plugins.live_routes(:regular, plugins)
    end

    assert_raise ArgumentError, ~r/duplicate plugin controller route/, fn ->
      Plugins.controller_routes(:regular_reduced, plugins)
    end

    assert [%{id: "test-tool"}] = Plugins.map_tools([TestRegistration])

    assert_raise ArgumentError, ~r/duplicate map tool id/, fn ->
      Plugins.map_tools(plugins)
    end
  end

  test "expands a descriptor's live routes using the router DSL" do
    ast =
      quote do
        CaseManager.Plugins.install_live_routes(:regular, TestRegistration)
      end

    assert Macro.to_string(Macro.expand_once(ast, __ENV__)) ==
             ~s|live("/plugin-dashboard", CaseManagerWeb.CaseLive.Dashboard, :index)|

    missing =
      quote do
        CaseManager.Plugins.install_live_routes(:regular, :missing_plugin)
      end

    assert {:__block__, _, []} = Macro.expand_once(missing, __ENV__)
  end

  test "consumers can query an unknown plugin and map tool" do
    assert Plugins.module_for(:missing_plugin) == nil
    refute Plugins.can_view?(:missing_plugin, nil)
    assert Plugins.available_map_tool("missing-plugin-tool") == nil
  end

  test "rejects invalid datasource placement, unsupported route groups and reserved map tool IDs" do
    modules = [TestInvalidRegistration]

    assert_raise ArgumentError, ~r/unsupported datasource placement/, fn ->
      Plugins.datasources(modules)
    end

    assert_raise ArgumentError, ~r/unsupported plugin route authorization/, fn ->
      Plugins.live_routes(:regular, modules)
    end

    assert_raise ArgumentError, ~r/unsupported plugin controller route authorization/, fn ->
      Plugins.controller_routes(:regular_reduced, modules)
    end

    assert_raise ArgumentError, ~r/conflicts with a core tool/, fn ->
      Plugins.map_tools(modules)
    end
  end

  test "optional datasource and controller route declarations may be omitted" do
    plugin = CaseManager.Plugins.TestRouterOverrideA
    assert Plugins.datasources([plugin]) == %{}
    assert Plugins.controller_routes(:regular_reduced, [plugin]) == []
  end

  test "route installers expand without adding routes for an unused authorization group" do
    assert {:__block__, _, []} =
             Macro.expand_once(
               quote(do: CaseManager.Plugins.install_live_routes(:test_unused)),
               __ENV__
             )

    assert {:__block__, _, []} =
             Macro.expand_once(
               quote(do: CaseManager.Plugins.install_controller_routes(:test_unused)),
               __ENV__
             )
  end
end
