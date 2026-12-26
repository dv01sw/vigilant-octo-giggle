defmodule CaseManager.Plugins.ConsumerPermissionsTest do
  use ExUnit.Case, async: false

  import CaseManager.Auth.Authorization
  import Mock

  alias CaseManager.Accounts.User
  alias CaseManagerWeb.Components.NavigationComponent

  test "map-only users still need an explicit plugin grant for another resource" do
    user = %User{role: :map_only}
    resource = CaseManager.SimplePosition
    refute can(user) |> read?(resource)

    with_mock CaseManager.Plugins, [:passthrough],
      permission_grants: fn ^user -> [{:read, resource}] end do
      assert can(user) |> read?(resource)
      refute can(user) |> update?(resource)
      refute can(user) |> read?(CaseManager.Cases.Case)
    end
  end

  test "places plugin links in the advanced menu when requested" do
    link = %{type: :link, label: "Plugin reports", to: "/plugin-report", placement: :advanced}

    with_mock CaseManager.Plugins, [:passthrough], nav_items: fn _, _ -> [link] end do
      for variant <- [nil, :custom] do
        items = NavigationComponent.nav_items(%User{role: :admin}, variant)

        assert %{items: advanced} =
                 Enum.find(items, &(&1.type == :group && &1.label == "Advanced"))

        assert %{type: :link, label: "Plugin reports", to: "/plugin-report"} in advanced
      end
    end
  end
end
