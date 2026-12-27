defmodule CaseManagerWeb.Components.NavigationComponentTest do
  use ExUnit.Case, async: true

  alias CaseManager.Accounts.User
  alias CaseManagerWeb.Components.NavigationComponent

  test "map-only mobile navigation omits links to case administration" do
    links = NavigationComponent.mobile_nav_items(%User{role: :map_only})
    assert Enum.any?(links, &match?(%{to: "/live-map"}, &1))
    refute Enum.any?(links, &match?(%{to: path} when path in ["/cases", "/users"], &1))
  end

  test "guests have no mobile navigation" do
    assert NavigationComponent.mobile_nav_items(nil) == []
  end

  test "a layout variant retains mobile profile and sign-out links" do
    user = %User{role: :admin, name: "Test User"}

    assert [%{label: "Test User", items: items}] =
             NavigationComponent.mobile_nav_items(user, :test_variant)

    assert Enum.any?(items, &match?(%{to: "/users/profile"}, &1))
    assert Enum.any?(items, &match?(%{to: "/users/log-out", method: :delete}, &1))
  end
end
